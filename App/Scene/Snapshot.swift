import UIKit

/// Бесшумный снимок: картинка рисуется заново, камера и системная съёмка не используются — звука нет вообще.
/// Ёлка в снимке стоит посередине, вся: над звездой немного воздуха, подставка — над подписью. Гирлянды горят все.
/// Крупные картинки разбираются по одной и сразу отпускаются, мелкие игрушки живут до конца одного снимка
enum Snapshot {
    static let size = CGSize(width: 1800, height: 3000)

    @MainActor
    static func render(_ state: SceneState, _ catalog: Catalog) async -> UIImage? {
        let mark = L("app.full")
        return await Task.detached(priority: .userInitiated) { autoreleasepool { draw(state, catalog, mark: mark) } }.value
    }

    private static func draw(_ s: SceneState, _ c: Catalog, mark: String) -> UIImage? {
        let tree = c.tree(s.tree), r = tree.shape.place(in: size, top: 0.02, floor: 0.96)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true; f.preferredRange = .standard
        var done = false
        let img = UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            let x = ctx.cgContext
            x.interpolationQuality = .high
            sky(tree.sky, in: x)
            x.saveGState()
            x.translateBy(x: r.minX, y: r.minY)
            done = scene(s, c, width: r.width, in: x)
            x.restoreGState()
            sign(mark, size)
        }
        return done ? img : nil
    }

    /// вся наряженная ёлка на прозрачном: сцена шириной w от начала координат. false — картинки ёлки нет
    static func scene(_ s: SceneState, _ c: Catalog, width w: CGFloat, in x: CGContext) -> Bool {
        let tree = c.tree(s.tree)
        guard autoreleasepool(invoking: { trunk(s.tree, tree.shape, w, in: x) }) else { return false }
        strands(s, c, set: tree.set, w, in: x)
        var ready: [String: UIImage] = [:], left: [String: Int] = [:]
        for i in s.items { left[toyArt(i, set: tree.set, w).key, default: 0] += 1 }
        for i in s.items { autoreleasepool { toy(i, set: tree.set, w, &ready, &left, in: x) } }
        for l in s.scribbles { autoreleasepool { BrushArt.draw(l, width: w, in: x) } }
        return true
    }

    private static func sky(_ colors: [String], in x: CGContext) {
        let list = colors.map { color($0).cgColor } as CFArray
        if let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: list, locations: nil) {
            x.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
    }

    private static func trunk(_ id: String, _ shape: TreeShape, _ w: CGFloat, in x: CGContext) -> Bool {
        if shape.photo != nil { return photo(id, shape, w, in: x) }
        guard let art = ArtStore.shared.decode(ArtPath.tree(id), side: 3000, keep: false) else { return false }
        let h = w / CGFloat(TreeShape.sceneAspect), th = CGFloat(shape.height) * h, tw = CGFloat(shape.width) * w
        art.draw(in: CGRect(x: CGFloat(shape.cx) * w - tw / 2, y: CGFloat(shape.top) * h, width: tw, height: th))
        return true
    }

    /// ёлка-фото: продление краёв и само фото, его края тают в продление (как TreePhoto на экране). Закрывает весь кадр
    private static func photo(_ id: String, _ shape: TreeShape, _ w: CGFloat, in x: CGContext) -> Bool {
        guard let p = shape.photoRect, let b = shape.bleedRect, let art = ArtStore.shared.decode(ArtPath.tree(id), side: 3000, keep: false) else { return false }
        let h = w / CGFloat(TreeShape.sceneAspect)
        func box(_ r: CGRect) -> CGRect { CGRect(x: r.minX * w, y: r.minY * h, width: r.width * w, height: r.height * h) }
        if let back = ArtStore.shared.decode(ArtPath.back(id), side: 1024, keep: false) { back.draw(in: box(b)) }
        let r = box(p), f = TreeShape.photoFeather
        x.beginTransparencyLayer(in: r, auxiliaryInfo: nil)
        art.draw(in: r)
        let clear = UIColor.black.withAlphaComponent(0).cgColor, solid = UIColor.black.cgColor
        if let gx = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [clear, solid, solid, clear] as CFArray, locations: [0, CGFloat(f.x), CGFloat(1 - f.x), 1]),
           let gy = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [clear, solid, solid, clear] as CFArray, locations: [0, CGFloat(f.y), CGFloat(1 - f.y), 1]) {
            x.setBlendMode(.destinationIn)
            x.drawLinearGradient(gx, start: CGPoint(x: r.minX, y: 0), end: CGPoint(x: r.maxX, y: 0), options: [])
            x.drawLinearGradient(gy, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: [])
            x.setBlendMode(.normal)
        }
        x.endTransparencyLayer()
        return true
    }

    private static func strands(_ s: SceneState, _ c: Catalog, set: String, _ w: CGFloat, in x: CGContext) {
        // р8: волнами по веткам и местами под передними веточками — как на экране
        let shape = c.shape(s.tree), cover = StrandArt.Cover.of(s.tree, shape: shape, width: w, pixels: nil)
        for k in [DecorKind.tinsel, .garland] {
            for l in s.strands where l.kind == k {
                guard let e = c.entry(k, l.art, tree: s.tree) else { continue }
                for walk in StrandForm.walks(l.path, kind: k, shape: shape) {
                    autoreleasepool {
                        if k == .tinsel { StrandArt.tinsel(walk, e, set: set, width: w, cover: cover, in: x) } else {
                            StrandArt.garland(walk, e, set: set, width: w, layer: .plain, cover: cover, in: x)
                            StrandArt.garland(walk, e, set: set, width: w, layer: .lit(nil), in: x)
                        }
                    }
                }
            }
        }
    }

    private static func toyArt(_ i: DecorItem, set: String, _ w: CGFloat) -> (path: String, px: Int, key: String) {
        let path = ArtPath.hanging(i.art, set: set), px = min(512, ArtStore.step(CGFloat(i.width) * w))
        return (path, px, ArtStore.key(path, px))
    }

    /// сколько разных игрушек держать разобранными: около 40 МБ
    private static let shelf = 24

    /// ready — уже разобранные мелкие игрушки: на ёлке их до 300, одинаковые рисуются из одной картинки.
    /// left — сколько таких ещё впереди: после последней картинка сразу отпускается
    private static func toy(_ i: DecorItem, set: String, _ w: CGFloat, _ ready: inout [String: UIImage], _ left: inout [String: Int], in x: CGContext) {
        let side = CGFloat(i.width) * w * Lift.scale, art = toyArt(i, set: set, w), more = (left[art.key] ?? 1) - 1
        guard let img = ready[art.key] ?? ArtStore.shared.lifted(art.path, side: art.px, keep: false) else { return }
        left[art.key] = more
        if more <= 0 { ready[art.key] = nil } else if ready.count < shelf { ready[art.key] = img }
        x.saveGState()
        x.translateBy(x: CGFloat(i.x) * w, y: CGFloat(i.y) * w / CGFloat(TreeShape.sceneAspect))
        x.rotate(by: CGFloat(i.angle))
        img.draw(in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        x.restoreGState()
    }

    /// мелкая подпись внизу слева: значок приложения, «App:» и имя, как в App Store, с тонкой чертой снизу
    static func sign(_ mark: String, _ size: CGSize) {
        let w = size.width, base = UIFont.systemFont(ofSize: w * 0.024, weight: .semibold)
        // на светлом полу надпись держит мягкая тень
        let shade = NSShadow()
        shade.shadowColor = UIColor.black.withAlphaComponent(0.55); shade.shadowBlurRadius = w * 0.006; shade.shadowOffset = .zero
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? base
        let ink: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(white: 1, alpha: 0.78), .shadow: shade]
        let side = font.lineHeight * 1.25, left = w * 0.03, mid = size.height - w * 0.03 - side / 2
        var x = left
        if let icon = ArtStore.shared.decode("ui/app_icon", side: 256, keep: false) {
            let box = CGRect(x: left, y: mid - side / 2, width: side, height: side), c = UIGraphicsGetCurrentContext()
            c?.saveGState()
            UIBezierPath(roundedRect: box, cornerRadius: side * 0.23).addClip()
            icon.draw(in: box, blendMode: .normal, alpha: 0.9)
            c?.restoreGState()
            x += side + w * 0.012
        }
        let y = mid - font.lineHeight / 2, head = "App: "
        let name = mark.hasPrefix(head) ? String(mark.dropFirst(head.count)) : mark
        if name != mark {
            (head as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: ink)
            x += (head as NSString).size(withAttributes: ink).width
        }
        (name as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: ink)
        let line = CGRect(x: x, y: y + font.lineHeight * 1.02, width: (name as NSString).size(withAttributes: ink).width, height: max(1, w * 0.0011))
        UIColor(white: 1, alpha: 0.6).setFill()
        UIRectFill(line)
    }

    private static func color(_ hex: String) -> UIColor {
        let v = UInt32(hex, radix: 16) ?? 0xF5F6F8
        return UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
}
