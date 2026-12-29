import UIKit

/// Пятно света одного цвета — готовой картинкой: пока палец ведёт гирлянду, свет не считается заново для каждой лампочки
enum GlowSpot {
    private static let side: CGFloat = 96
    private static let lock = NSLock()
    private static var kept: [String: CGImage] = [:]
    private static let guarded: Void = MemoryGuard.add { _ in clear() }

    static func clear() {
        lock.lock(); defer { lock.unlock() }
        kept = [:]
    }

    static func image(_ hex: String) -> CGImage? {
        _ = guarded
        lock.lock(); defer { lock.unlock() }
        if let c = kept[hex] { return c }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let c = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { ctx in
            Halo(hex).wide(CGPoint(x: side / 2, y: side / 2), radius: side / 2, in: ctx.cgContext)
        }.cgImage
        if kept.count > 36 { kept = [:] }
        kept[hex] = c
        return c
    }
}
