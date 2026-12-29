import UIKit
import ImageIO

/// Картинки приложения: каждая читается сразу нужного размера в фоне и лежит в ArtCache, пока нужна
final class ArtStore: @unchecked Sendable {
    static let shared = ArtStore()

    private let cache = ArtCache()
    private let lock = NSLock()
    private var urls: [String: URL?] = [:]
    let root = Bundle.main.resourceURL?.appendingPathComponent("Res", isDirectory: true)

    private init() { MemoryGuard.add { [weak self] _ in self?.trim() } }

    /// всё, что не на экране, — из памяти
    func trim() { cache.clear() }

    /// картинки, чей путь начинается так: «modern/», «free/», «file:»
    func drop(_ prefix: String) { cache.drop(prefix) }

    var catalogURL: URL? { root?.appendingPathComponent("catalog.json") }

    /// путь внутри Res без расширения; «file:» — готовый адрес (снимки галереи)
    func url(_ path: String) -> URL? {
        if path.hasPrefix("file:") { return URL(string: path) }
        lock.lock(); defer { lock.unlock() }
        if let known = urls[path] { return known }
        var found: URL?
        for ext in ["webp", "png", "jpg"] {
            if let u = root?.appendingPathComponent(path + "." + ext), FileManager.default.fileExists(atPath: u.path) { found = u; break }
        }
        urls[path] = .some(found)
        return found
    }

    func exists(_ path: String) -> Bool { url(path) != nil }

    /// ступени размера: одна и та же картинка не разбирается заново из-за пары точек
    static func step(_ pixels: CGFloat) -> Int {
        for s in [64, 128, 256, 512, 640, 1024, 1400, 1800] where pixels <= CGFloat(s) { return s }
        return 3000
    }

    /// lift — та же картинка со своей тенью
    static func key(_ path: String, _ side: Int, lift: Bool = false) -> String { "\(path)|\(side)\(lift ? "^" : "")" }

    func cached(_ path: String, side: Int, lift: Bool = false) -> UIImage? { cache.get(Self.key(path, side, lift: lift)) }

    /// игрушка вместе с мягкой тенью: видно, что она висит поверх веток. Тень рисуется один раз и лежит в готовой картинке,
    /// поэтому движение ничего не стоит. Холст больше картинки в Lift.scale раз
    func lifted(_ path: String, side: Int, keep: Bool = true) -> UIImage? {
        let key = Self.key(path, side, lift: true)
        if let c = cache.get(key) { return c }
        guard let img = decode(path, side: side, keep: false) else { return nil }
        let out = Lift.draw(img)
        if keep, let cg = out.cgImage { cache.put(out, key, cost: cg.bytesPerRow * cg.height) }
        return out
    }

    /// разобрать картинку (крупные — вызывать в фоне)
    func decode(_ path: String, side: Int, keep: Bool = true) -> UIImage? {
        let key = Self.key(path, side)
        if let c = cache.get(key) { return c }
        guard let u = url(path), let src = CGImageSourceCreateWithURL(u as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let opt: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: side]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opt as CFDictionary) else { return nil }
        let img = UIImage(cgImage: cg)
        if keep { cache.put(img, key, cost: cg.bytesPerRow * cg.height) }
        return img
    }
}

/// Очередь разбора: по одной картинке, поэтому память не скачет. Две дорожки — сцена не ждёт миниатюры ленты
actor ArtLane {
    static let scene = ArtLane()
    static let strip = ArtLane()

    func load(_ path: String, side: Int, lift: Bool = false) -> UIImage? {
        // значок ленты разбираем, даже если карточка уже проехала: вернётся — картинка готова. Снимки и сцену — нет, они тяжёлые
        if Task.isCancelled, self !== ArtLane.strip || path.hasPrefix("file:") || path.hasPrefix("gallery/") { return nil }
        return autoreleasepool { lift ? ArtStore.shared.lifted(path, side: side) : ArtStore.shared.decode(path, side: side) }
    }
}
