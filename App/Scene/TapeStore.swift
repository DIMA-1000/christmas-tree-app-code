import UIKit
import ImageIO

/// Полоска мишуры или провода, нарезанная на ломтики. Размеры — в точках листа, картинка может быть мельче
struct Tape {
    let slices: [CGImage]
    let sliceWidth: CGFloat
    let step: CGFloat
    let height: CGFloat
}

/// Нарезанные полоски: в памяти не больше восьми последних, того размера, что виден на экране
enum TapeStore {
    private static let limit = 12
    private static let lock = NSLock()
    /// последняя взятая — в конце
    private static var kept: [(key: String, tape: Tape)] = []
    private static let guarded: Void = MemoryGuard.add { _ in clear() }

    static func clear() { drop("") }

    /// выбросить полоски, чей путь начинается так («modern/»)
    static func drop(_ prefix: String) {
        lock.lock(); defer { lock.unlock() }
        kept.removeAll { $0.key.hasPrefix(prefix) }
    }

    /// width — длина узора, zoom — сколько точек экрана в точке листа; nil — для снимка: полный размер, в памяти не остаётся.
    /// solid — мишура (владелец 24.12): края фольги плотные, без полупрозрачной дымки
    static func tape(_ path: String, width: CGFloat, step: Double, zoom: CGFloat?, solid: Bool = false) -> Tape? {
        guard width > 0 else { return nil }
        // у картинки справа запас 32 точки — продолжение узора
        guard let zoom else { return autoreleasepool { cut(path, side: 1024, width: width, wanted: CGFloat(step), solid: solid) } }
        _ = guarded
        let side = ArtStore.step((width + 32) * zoom), key = "\(path)|\(side)|\(solid)"
        if let t = take(key) { return t }
        guard let t = autoreleasepool(invoking: { cut(path, side: side, width: width, wanted: CGFloat(step), solid: solid) }) else { return nil }
        put(key, t)
        return t
    }

    private static func take(_ key: String) -> Tape? {
        lock.lock(); defer { lock.unlock() }
        guard let i = kept.firstIndex(where: { $0.key == key }) else { return nil }
        let one = kept.remove(at: i)
        kept.append(one)
        return one.tape
    }

    private static func put(_ key: String, _ t: Tape) {
        lock.lock(); defer { lock.unlock() }
        kept.removeAll { $0.key == key }
        kept.append((key, t))
        if kept.count > limit { kept.removeFirst(kept.count - limit) }
    }

    /// соседние ломтики чуть перекрываются — швов не видно
    private static func cut(_ path: String, side: Int, width: CGFloat, wanted: CGFloat, solid: Bool) -> Tape? {
        guard let raw = ArtStore.shared.decode(path, side: side, keep: false)?.cgImage, let full = size(path), full.width > 0 else { return nil }
        guard let cg = solid ? dense(raw) : raw else { return nil }
        let f = min(1, CGFloat(cg.width) / full.width)
        let n = max(1, Int((width / wanted).rounded())), step = width / CGFloat(n), w = (min(step * 1.45, step + 30) * f).rounded(.up)
        let slices = (0..<n).compactMap { cg.cropping(to: CGRect(x: (CGFloat($0) * step * f).rounded(), y: 0, width: w, height: CGFloat(cg.height))) }
        guard slices.count == n else { return nil }
        return Tape(slices: slices, sliceWidth: w / f, step: step, height: full.height)
    }

    /// плотность края по StrandSpec.solidEdge — одна таблица на все полоски
    private static let edge: [UInt16] = (0..<256).map { UInt16(StrandSpec.solidEdge($0)) }

    /// р8 (владелец 24.12, «никакой прозрачности»): та же фольга, но её края плотные — полупрозрачная дымка по краю картинки
    /// убирается, колючие пряди целиком плотные; цвет пикселей тот же (картинка-файл не меняется)
    private static func dense(_ cg: CGImage) -> CGImage? {
        let w = cg.width, h = cg.height
        guard w > 0, h > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var px = [UInt8](repeating: 0, count: w * h * 4)
        return px.withUnsafeMutableBytes { b -> CGImage? in
            guard let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            let p = b.bindMemory(to: UInt8.self)
            for i in stride(from: 0, to: p.count, by: 4) {
                let a = UInt16(p[i + 3])
                guard a > 0, a < 255 else { continue }
                let n = edge[Int(a)]
                // цвет хранится умноженным на плотность: пересчитать под новую
                for k in 0..<3 { p[i + k] = UInt8(min(n, UInt16(p[i + k]) * n / a)) }
                p[i + 3] = UInt8(n)
            }
            return c.makeImage()
        }
    }

    /// настоящий размер картинки — из заголовка файла
    private static func size(_ path: String) -> CGSize? {
        guard let u = ArtStore.shared.url(path), let s = CGImageSourceCreateWithURL(u as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return CGSize(width: w, height: h)
    }
}
