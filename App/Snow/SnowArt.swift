import UIKit
import CoreGraphics

/// р9 (владелец 24.12): цвета снега. Розовый — насыщенный ярко-розовый и непрозрачный; светящийся (блестящий) — белый с белым светом вокруг.
/// Обычный белый и синий не меняются. Те же значения берут показ, картинка и ролик (через SnowArt.image)
enum SnowLook {
    /// ярко-розовый: розовая снежинка получает его цвет, светлота — своя (узор кристалла виден)
    static let pink = (r: 1.0, g: 0.2, b: 0.58)
    /// после перекраски чуть углубить розовый (умножение): светлые места не уходят в белый
    static let pinkDeep = (r: 1.0, g: 0.84, b: 0.93)
    /// розовый не просвечивает: прозрачность частиц розового снега
    static let pinkAlpha: Float = 1
    /// светящийся снег: насколько поднять к белому саму снежинку (0 — как есть, 1 — чисто белая)
    static let whiten = 0.55
    /// белое гало вокруг искорки: картинка во столько раз шире самой точки
    static let halo: CGFloat = 3.2
    /// гало поменьше вокруг кристаллов светящегося снега
    static let crystalHalo: CGFloat = 1.8
    /// яркость гало в середине (искорки / кристаллы)
    static let haloAlpha = 0.62
    static let crystalHaloAlpha = 0.34
}

/// Готовые картинки снежинок с цветом р9: перекраска розового, белое гало светящегося. Небольшой кэш (NSCache сам чистится при нехватке памяти);
/// ключ с версией «snow9» — старые картинки с новыми не путаются. Можно звать не с главного потока
enum SnowArt {
    private final class Box { let image: CGImage; init(_ i: CGImage) { image = i } }
    private static let cache: NSCache<NSString, Box> = {
        let c = NSCache<NSString, Box>()
        c.countLimit = 160
        c.totalCostLimit = 12 << 20
        return c
    }()

    /// картинка частицы: side — сторона самой снежинки в пикселях; с гало картинка шире во столько раз, сколько f.halo
    static func image(_ f: SnowFlake, side: Int) -> CGImage? {
        let side = max(1, side)
        let key = "snow9|\(f.art)|\(side)|\(f.vivid ? 1 : 0)|\(Int((f.halo * 100).rounded()))" as NSString
        if let b = cache.object(forKey: key) { return b.image }
        guard let src = ArtStore.shared.decode(f.art, side: side, keep: false)?.cgImage else { return nil }
        let out: CGImage? = autoreleasepool {
            if f.vivid { return recolor(src, pink: true) }
            if f.halo > 1 { return glow(recolor(src, pink: false) ?? src, k: f.halo, strength: f.glow ? SnowLook.haloAlpha : SnowLook.crystalHaloAlpha) }
            return src
        }
        guard let img = out else { return src }
        cache.setObject(Box(img), forKey: key, cost: max(1, img.bytesPerRow * img.height))
        return img
    }

    /// для первого экрана (StartSnow): розовая снежинка по пути картинки
    static func pink(_ art: String, side: Int) -> CGImage? {
        var f = SnowFlake(art: art, points: 1, speed: 1, count: 1, alpha: 1, spin: 0)
        f.vivid = true
        return image(f, side: side)
    }

    private static func context(_ w: Int, _ h: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// pink: цвет ярко-розовый (светлота своя) и почти без прозрачности; иначе — поднять к белому
    private static func recolor(_ src: CGImage, pink: Bool) -> CGImage? {
        let w = src.width, h = src.height
        guard w > 0, h > 0, let x = context(w, h) else { return nil }
        x.draw(src, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = x.data else { return nil }
        let row = x.bytesPerRow, p = data.bindMemory(to: UInt8.self, capacity: row * h)
        let P = SnowLook.pink, D = SnowLook.pinkDeep, lp = lum(P.r, P.g, P.b), up = SnowLook.whiten
        for j in 0..<h {
            for i in 0..<w {
                let o = j * row + i * 4, a8 = p[o + 3]
                guard a8 > 0 else { continue }
                let a = Double(a8) / 255
                var r = Double(p[o]) / 255 / a, g = Double(p[o + 1]) / 255 / a, b = Double(p[o + 2]) / 255 / a
                var na = a
                if pink {
                    // оттенок и насыщенность розового, светлота пикселя (как режим «цвет»), потом чуть глубже
                    let d = lum(r, g, b) - lp
                    (r, g, b) = clip(P.r + d, P.g + d, P.b + d)
                    r *= D.r; g *= D.g; b *= D.b
                    // непрозрачнее: прозрачность 0,5 становится 0,75, 0,8 — 0,96
                    na = 1 - (1 - a) * (1 - a)
                } else {
                    r += (1 - r) * up; g += (1 - g) * up; b += (1 - b) * up
                }
                p[o] = byte(r * na); p[o + 1] = byte(g * na); p[o + 2] = byte(b * na); p[o + 3] = byte(na)
            }
        }
        return x.makeImage()
    }

    /// белое мягкое гало (свет вокруг) и снежинка по центру
    private static func glow(_ src: CGImage, k: CGFloat, strength: Double) -> CGImage? {
        let s = max(src.width, src.height), n = Int((CGFloat(s) * k).rounded(.up))
        guard n > 0, let x = context(n, n), let data = x.data else { return src }
        let row = x.bytesPerRow, p = data.bindMemory(to: UInt8.self, capacity: row * n), c = Double(n) / 2
        for j in 0..<n {
            for i in 0..<n {
                let dx = (Double(i) + 0.5 - c) / c, dy = (Double(j) + 0.5 - c) / c, d2 = dx * dx + dy * dy
                guard d2 < 1 else { continue }
                // мягкий спад к краю: у края почти ноль, без ступеньки
                let a = strength * exp(-4.2 * d2) * (1 - d2)
                let v = byte(a), o = j * row + i * 4
                p[o] = v; p[o + 1] = v; p[o + 2] = v; p[o + 3] = v
            }
        }
        x.draw(src, in: CGRect(x: (n - src.width) / 2, y: (n - src.height) / 2, width: src.width, height: src.height))
        return x.makeImage()
    }

    private static func lum(_ r: Double, _ g: Double, _ b: Double) -> Double { 0.3 * r + 0.59 * g + 0.11 * b }

    private static func clip(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
        let l = lum(r, g, b), lo = min(r, g, b), hi = max(r, g, b)
        var c = (r, g, b)
        if lo < 0, l - lo > 0 { let k = l / (l - lo); c = (l + (c.0 - l) * k, l + (c.1 - l) * k, l + (c.2 - l) * k) }
        if hi > 1, hi - l > 0 { let k = (1 - l) / (hi - l); c = (l + (c.0 - l) * k, l + (c.1 - l) * k, l + (c.2 - l) * k) }
        return c
    }

    private static func byte(_ v: Double) -> UInt8 { UInt8(max(0, min(255, (v * 255).rounded()))) }
}
