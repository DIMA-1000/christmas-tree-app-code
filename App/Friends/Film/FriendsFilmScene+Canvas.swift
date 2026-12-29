import UIKit

/// Ролик «С друзьями»: холст кадра и то, что рисуется один раз, — фон, тень на полу, лампочки, подписи и шрифты (конец ролика — FriendsFilmEnd)
extension FriendsFilmScene {
    // MARK: основа

    /// холст кадра: BGRA, начало слева вверху, как у UIKit
    static func bitmap() -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        flip(c)
        return c
    }

    static func flip(_ c: CGContext) {
        c.translateBy(x: 0, y: CGFloat(height))
        c.scaleBy(x: 1, y: -1)
        c.interpolationQuality = .high
    }

    /// рисовать картинками UIKit в этот холст
    @discardableResult
    static func with<T>(_ c: CGContext, _ f: () -> T) -> T {
        UIGraphicsPushContext(c)
        defer { UIGraphicsPopContext() }
        return autoreleasepool { f() }
    }

    /// начало координат — в углу сцены
    @discardableResult
    static func inScene<T>(_ r: CGRect, _ c: CGContext, _ f: () -> T) -> T {
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x: r.minX, y: r.minY)
        return f()
    }

    static func paint(_ img: CGImage, in c: CGContext) {
        with(c) { UIImage(cgImage: img).draw(in: CGRect(origin: .zero, size: size)) }
    }

    /// фон показа: выбранная картинка и тень на полу; без неё — чернота и луна
    static func drawBack(_ plan: FriendsFilmPlan, _ scene: SceneState, shape: TreeShape, r: CGRect, in c: CGContext) {
        with(c) {
            let S = size, mid = CGPoint(x: S.width / 2, y: S.height / 2)
            let dark = [UIColor(red: 0x1B / 255, green: 0x18 / 255, blue: 0x1F / 255, alpha: 1).cgColor, UIColor(red: 0x08 / 255, green: 0x07 / 255, blue: 0x0A / 255, alpha: 1).cgColor]
            if let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: dark as CFArray, locations: [0, 1]) {
                c.drawRadialGradient(g, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: S.height * 0.6, options: [.drawsAfterEndLocation])
            }
            if let path = plan.back, let img = ArtStore.shared.decode(path, side: 3000, keep: false) {
                img.draw(in: ShowWall.place(path, image: img.size, in: S))
                floor(shape, r, in: c)
            } else if ShowMoon.needed(scene), let m = ArtStore.shared.lifted(ShowMoon.path, side: 512, keep: false) {
                let d = S.width * ShowMoon.side * Lift.scale
                m.draw(in: CGRect(x: S.width * ShowMoon.x - d / 2, y: S.height * ShowMoon.y - d / 2, width: d, height: d))
            }
        }
    }

    /// тень на полу, как на показе
    private static func floor(_ shape: TreeShape, _ r: CGRect, in c: CGContext) {
        let w = r.width, d = w * CGFloat(shape.standWidth), tree = w * CGFloat(shape.far * shape.width) * 2, dot = w / 393
        let at = CGPoint(x: r.minX + CGFloat(shape.cx) * w, y: r.minY + CGFloat(shape.bottom) * r.height)
        for (p, width, flat, k) in [(CGPoint(x: at.x, y: at.y - d * 0.04), tree * 0.95, CGFloat(0.16), CGFloat(0.24)), (CGPoint(x: at.x, y: at.y - d * 0.05), d * 1.4, 0.2, 0.5),
                                    (CGPoint(x: at.x, y: at.y - 2 * dot), d * 1.05, 0.09, 0.75)] {
            let colors = [UIColor.black.withAlphaComponent(k).cgColor, UIColor.black.withAlphaComponent(k * 0.6).cgColor, UIColor.black.withAlphaComponent(0).cgColor]
            guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: [0, 0.55, 1]) else { continue }
            c.saveGState()
            c.translateBy(x: p.x, y: p.y)
            c.scaleBy(x: 1, y: flat)
            c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: width / 2, options: [])
            c.restoreGState()
        }
    }

    /// только горящие лампочки на прозрачном — непустым куском и его местом в кадре (р8: мерцание в кадре — только этот кусок)
    static func lightsLayer(_ s: SceneState, _ cat: Catalog, set: String, r: CGRect) -> (UIImage, CGRect)? {
        let lines = s.strands.filter { $0.kind == .garland }
        guard !lines.isEmpty, let c = clearBitmap() else { return nil }
        wipe(c)
        with(c) {
            inScene(r, c) {
                for l in lines {
                    guard let e = cat.entry(l.kind, l.art, tree: s.tree) else { continue }
                    // р8: лампочки на той же волне, что провод
                    for walk in StrandForm.walks(l.path, kind: l.kind, shape: cat.shape(s.tree)) {
                        autoreleasepool { StrandArt.garland(walk, e, set: set, width: r.width, layer: .lit(nil), in: c) }
                    }
                }
            }
        }
        return trim(c)
    }

    private static func clearBitmap() -> CGContext? { bitmap() }

    /// р8: холст кадра — прозрачный
    static func wipe(_ c: CGContext) {
        if let d = c.data { memset(d, 0, c.bytesPerRow * c.height) }
    }

    /// р8: прозрачный холст кадра → только его непустой кусок (отдельная плотная картинка) и место куска в кадре; пусто — nil
    static func trim(_ c: CGContext) -> (UIImage, CGRect)? {
        guard let src = c.data, c.bitsPerPixel == 32 else { return c.makeImage().map { (UIImage(cgImage: $0), CGRect(origin: .zero, size: size)) } }
        guard let b = FilmPlate.box(src, rowBytes: c.bytesPerRow, width: c.width, height: c.height),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let out = CGContext(data: nil, width: b.w, height: b.h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
              let dst = out.data else { return nil }
        FilmPlate.crop(src, rowBytes: c.bytesPerRow, x: b.x, y: b.y, w: b.w, h: b.h, to: dst, rowBytes: out.bytesPerRow)
        guard let img = out.makeImage() else { return nil }
        return (UIImage(cgImage: img), CGRect(x: b.x, y: b.y, width: b.w, height: b.h))
    }

    /// подпись этапа «5:00»: цифры крупно, тонкая тень
    static func label(_ text: String) -> UIImage? {
        let f = fit(text, size: 54, bold: false, width: 1000), shade = NSShadow()
        shade.shadowColor = UIColor.black.withAlphaComponent(0.55); shade.shadowBlurRadius = 8; shade.shadowOffset = .zero
        let ink: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: UIColor(white: 1, alpha: 0.95), .shadow: shade]
        let s = (text as NSString).size(withAttributes: ink), box = CGSize(width: ceil(s.width) + 24, height: ceil(f.lineHeight) + 12)
        let fm = UIGraphicsImageRendererFormat()
        fm.scale = 1; fm.opaque = false
        return UIGraphicsImageRenderer(size: box, format: fm).image { _ in (text as NSString).draw(at: CGPoint(x: 0, y: 4), withAttributes: ink) }
    }

    /// текст в одну-две строки шириной width: самый крупный шрифт от size до least. Слова — по пробелам;
    /// без пробелов (японский, китайский) — куски после «、・，», а не влезло и так — по знакам
    static func wrap(_ text: String, size: CGFloat, least: CGFloat, width: CGFloat) -> (UIFont, [String]) {
        var parts: [String] = []
        if text.contains(" ") { parts = text.split(separator: " ").map { String($0) + " " } } else {
            var cur = ""
            for ch in text { cur.append(ch); if "、。・，,！".contains(ch) { parts.append(cur); cur = "" } }
            if !cur.isEmpty { parts.append(cur) }
        }
        for tokens in [parts, text.map { String($0) }] {
            var s = size
            while true {
                let base = UIFont.systemFont(ofSize: s, weight: .bold)
                let f = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: s) } ?? base
                var lines: [String] = [], cur = ""
                for w in tokens {
                    let next = cur + w
                    if cur.isEmpty || (next.trimmingCharacters(in: .whitespaces) as NSString).size(withAttributes: [.font: f]).width <= width { cur = next } else {
                        lines.append(cur.trimmingCharacters(in: .whitespaces)); cur = w
                    }
                }
                if !cur.isEmpty { lines.append(cur.trimmingCharacters(in: .whitespaces)) }
                if lines.count <= 2 { return (f, lines) }
                if s <= least { break }
                s -= 2
            }
        }
        return wrap(text, size: least - 6, least: least - 6, width: .greatestFiniteMagnitude)
    }

    /// шрифт, с которым строка влезает в ширину; не мельче трети
    static func fit(_ text: String, size: CGFloat, bold: Bool, width: CGFloat) -> UIFont {
        var s = size
        while true {
            let base = UIFont.systemFont(ofSize: s, weight: bold ? .bold : .semibold)
            let f = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: s) } ?? base
            if s <= size * 0.34 || (text as NSString).size(withAttributes: [.font: f]).width <= width { return f }
            s -= 2
        }
    }

    static func color(_ hex: String) -> UIColor {
        let v = UInt32(hex, radix: 16) ?? 0xFFFFFF
        return UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
}
