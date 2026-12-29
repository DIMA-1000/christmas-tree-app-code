import UIKit

/// Игрушечная луна слева вверху, когда ёлку показывают на чёрном. Места — доли экрана: на картинке она там же
enum ShowMoon {
    static let path = "common/lx_s16"
    static let x: CGFloat = 0.17, y: CGFloat = 0.21, side: CGFloat = 0.19
    private static let moons: Set<String> = ["lx_s15", "lx_s16", "lx_s17"]

    /// человек уже повесил свою луну — вторая не нужна
    static func needed(_ s: SceneState) -> Bool { !s.items.contains { moons.contains($0.art) } }
}

/// Ёлка в картинках: вся, от верхушки до низа подставки. Всё считается от формы ёлки
extension TreeShape {
    /// украшение-верхушка
    private static let crown = 0.17 * DecorScale.big

    /// верх верхушки в долях высоты сцены
    var crownTop: Double { min(tip.y, tip.y + Self.topperSeat - Self.crown * Self.sceneAspect) }
    /// ширина подставки в долях ширины сцены
    var standWidth: Double { (stand ?? 0.2) * 2 * width }

    /// место сцены в картинке: ось ёлки посередине, верхушка не выше top, низ подставки ровно на floor (доли высоты картинки)
    func place(in size: CGSize, top: CGFloat, floor: CGFloat) -> CGRect {
        let tall = size.height * (floor - top) / CGFloat(bottom - crownTop), wide = size.width * 0.94 / CGFloat(max(0.1, far * width) * 2)
        let w = min(wide, tall * CGFloat(Self.sceneAspect)), h = w / CGFloat(Self.sceneAspect)
        return CGRect(x: size.width / 2 - CGFloat(cx) * w, y: size.height * floor - CGFloat(bottom) * h, width: w, height: h)
    }
}

/// Картинка показа 9:16, какой её отправляют: выбранный фон (без него — чернота и луна), наряженная ёлка в огнях, снег (половина за ёлкой, половина спереди) и название приложения слева внизу.
/// Ёлка-фото — целиком, на своём фото во весь кадр
extension Snapshot {
    static let showSize = CGSize(width: 1440, height: 2560)

    /// готовый JPEG во временной папке (ShareFile: у каждой картинки своя, убирается после отправки); nil — не получилось.
    /// р8: рисуется заранее, при открытии показа (ShowPicture), — вызывать в фоне; mark — название приложения (L("app.full")) с главного потока
    static func showFile(_ state: SceneState, _ catalog: Catalog, back: String?, snow: SnowKind?, mark: String) -> URL? {
        autoreleasepool {
            guard let d = drawShow(state, catalog, back: back, snow: snow, mark: mark)?.jpegData(compressionQuality: 0.95) else { return nil }
            return ShareFile.put(d, "tree.jpg")
        }
    }

    private static func drawShow(_ s: SceneState, _ c: Catalog, back: String?, snow kind: SnowKind?, mark: String) -> UIImage? {
        let W = showSize.width, H = showSize.height, shape = c.shape(s.tree)
        // ёлка во всю высоту, подставка — чуть выше подписи
        let r = shape.place(in: showSize, top: 0.035, floor: 0.93), w = r.width
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true; f.preferredRange = .standard
        var done = false
        let img = UIGraphicsImageRenderer(size: showSize, format: f).image { ctx in
            let x = ctx.cgContext
            x.interpolationQuality = .high
            dark(in: x)
            // ёлка-фото приносит свой фон: ни фона показа, ни луны, ни тени
            let own = shape.photo != nil, behind = !own && autoreleasepool { wall(back, in: x) }
            if !behind, !own, ShowMoon.needed(s), let m = ArtStore.shared.lifted(ShowMoon.path, side: 512, keep: false) {
                let d = W * ShowMoon.side * Lift.scale
                m.draw(in: CGRect(x: W * ShowMoon.x - d / 2, y: H * ShowMoon.y - d / 2, width: d, height: d))
            }
            x.saveGState()
            x.translateBy(x: r.minX, y: r.minY)
            if behind { floor(shape, w, in: x) }
            x.restoreGState()
            // р9 (владелец 24.12): половина снега — за ёлкой (ёлка рисуется поверх); у ёлки-фото фон свой — весь снег спереди
            if !own { autoreleasepool { FilmSnow(kind: kind, width: W, depth: .back).draw(t: 7, in: x, size: showSize) } }
            x.saveGState()
            x.translateBy(x: r.minX, y: r.minY)
            done = scene(s, c, width: w, in: x)
            x.restoreGState()
            // 23.12: выбранный кнопками снег — как на экране; «без снега» — без снега. р9: вторая половина — спереди, по ёлке и украшениям
            autoreleasepool { FilmSnow(kind: kind, width: W, depth: own ? .all : .front).draw(t: 7, in: x, size: showSize) }
            sign(mark, showSize)
        }
        return done ? img : nil
    }

    /// выбранный фон во весь кадр; false — без фона
    private static func wall(_ path: String?, in x: CGContext) -> Bool {
        guard let path, let img = ArtStore.shared.decode(path, side: 3000, keep: false) else { return false }
        img.draw(in: ShowWall.place(path, image: img.size, in: showSize))
        return true
    }

    /// тень на полу, как на экране (FloorShadow)
    private static func floor(_ shape: TreeShape, _ w: CGFloat, in x: CGContext) {
        let d = w * CGFloat(shape.standWidth), tree = w * CGFloat(shape.far * shape.width) * 2
        let at = CGPoint(x: CGFloat(shape.cx) * w, y: CGFloat(shape.bottom) * w / CGFloat(TreeShape.sceneAspect)), dot = w / 393
        spot(CGPoint(x: at.x, y: at.y - d * 0.04), tree * 0.95, 0.16, 0.24, in: x)
        spot(CGPoint(x: at.x, y: at.y - d * 0.05), d * 1.4, 0.2, 0.5, in: x)
        spot(CGPoint(x: at.x, y: at.y - 2 * dot), d * 1.05, 0.09, 0.75, in: x)
    }

    private static func spot(_ p: CGPoint, _ width: CGFloat, _ flat: CGFloat, _ k: CGFloat, in x: CGContext) {
        let c = [UIColor.black.withAlphaComponent(k).cgColor, UIColor.black.withAlphaComponent(k * 0.6).cgColor, UIColor.black.withAlphaComponent(0).cgColor]
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: c as CFArray, locations: [0, 0.55, 1]) else { return }
        x.saveGState()
        x.translateBy(x: p.x, y: p.y)
        x.scaleBy(x: 1, y: flat)
        x.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: width / 2, options: [])
        x.restoreGState()
    }

    private static func dark(in x: CGContext) {
        let a = UIColor(red: 0x1B / 255, green: 0x18 / 255, blue: 0x1F / 255, alpha: 1), b = UIColor(red: 0x08 / 255, green: 0x07 / 255, blue: 0x0A / 255, alpha: 1)
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1]) else { return }
        let mid = CGPoint(x: showSize.width / 2, y: showSize.height / 2)
        x.drawRadialGradient(g, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: showSize.height * 0.6, options: [.drawsAfterEndLocation])
    }
}
