import UIKit

/// Что нужно ролику: всё собрано на главном потоке, дальше ролик рисуется в фоне сам
struct FriendsFilmPlan: Sendable {
    let tree: String
    /// повешенное по порядку seq
    let list: [FriendsPlacement]
    let catalog: Catalog
    /// номер участника → его значок (lx_…)
    let emblems: [Int: String]
    /// номера участников по порядку: место у края кадра
    let seats: [Int]
    /// сколько секунд украшали
    let seconds: Double
    /// фон показа; nil — чернота и луна. 23.12: фон создателя ёлки
    let back: String?
    /// 23.12: снег создателя ("pink", "sparkle", "white", "none")
    let snow: String
    /// приглашение «Укрась ёлку с друзьями под розовым снегом — бесплатно» и название приложения
    let end: String
    let app: String
    /// 23.12 (владелец): QR в конце ролика ведёт на страницу приложения в App Store; name — название под значком (InfoPlist): «App · …» внизу слева
    let store: String
    let name: String
}

/// Кадры ролика: рисует одну секунду t в холст 1080×1920 (FriendsFilmWriter пишет их в файл)
protocol FilmFrames: AnyObject {
    func frame(_ t: Double, in x: CGContext)
}

/// летящая линия готовой картинкой: где она в кадре; nil — линия пустая
struct FilmSprite {
    let image: UIImage?
    let at: CGRect
}

/// Кадры ролика 1080×1920, 22.12 (владелец) — эпизодами: ёлка собирается этапами «0:00 → 5:00 → …»,
/// украшения прилетают по дуге с той стороны, где у края кадра «сидит» друг (его значок), рядом летит значок друга.
/// Всё, что стоит на месте, нарисовано один раз: фон с ёлкой и долетевшими украшениями, готовая ёлка, лампочки, подписи, конец.
/// р8 (владелец 24.12, «Поделиться» ждала ~30 с): неподвижная основа кадра (готовая ёлка или ёлка с долетевшими украшениями)
/// копируется в кадр строками памяти (FilmPlate), а не рисуется; лампочки — только своим куском; летящая гирлянда или мишура
/// рисуется один раз за полёт готовой картинкой. В кадре рисуется только то, что движется: снег, мерцание огней, полёт, салют, конец.
/// Части: здесь — сборка и кадр; полёт, друзья и салют — FriendsFilmScene+Flight; холст, фон, конец и шрифты — FriendsFilmScene+Canvas
final class FriendsFilmScene: FilmFrames {
    static let width = 1080, height = 1920
    static var size: CGSize { CGSize(width: width, height: height) }
    /// цвета друзей: тонкое кольцо у значка и след полёта
    private static let inks = ["FF9CC8", "FFD27A", "9FE3D2", "C9B2F5", "8FD0FF", "FFB38A", "B8F28F", "FFFFFF"]

    let plan: FriendsFilmPlan
    let set: String
    /// место сцены 3:5 в кадре
    let r: CGRect
    let ep: FriendsEpisodes.Plan
    let bursts: [FriendsSalute.Burst]

    /// готовая ёлка в огнях: холст (основа кадра копией памяти) и картинка (наплывы); лампочки отдельно — для мерцания,
    /// только непустым куском (lit — его место в кадре); конец ролика: подпись «App · …» и стеклянная карточка с QR
    private let fullPlate: CGContext
    private let full: UIImage
    let lights: UIImage?
    let lit: CGRect
    private let card: UIImage?
    private let mark: UIImage?
    /// ёлка, на которую украшения ложатся по очереди
    private let build: CGContext
    /// р8: летящие линии готовыми картинками (номер вещи → картинка и место в кадре) и холст, на котором их рисуют
    var sprites: [Int: FilmSprite] = [:]
    var scratch: CGContext?
    /// сколько украшений уже лежит в основе
    private(set) var baked = 0
    var toys: [String: UIImage] = [:]
    var badges: [String: UIImage] = [:]
    /// р8: передние веточки ёлки (пусто — у ёлки их нет); nil — ещё не разбирали
    var covers: [StrandArt.Cover]?
    /// снег создателя ёлки (scene: FilmSnow). р9 (владелец 24.12): половина за ёлкой (вне контура ёлки), половина спереди — по ёлке
    private let snowBack: FilmSnow
    private let snowFront: FilmSnow
    /// весь кадр без контура ёлки (чёт-нечет): там идёт задний снег
    private let around: CGPath
    /// куда садится каждая вещь (точка кадра) и чьё место у края; места друзей и их цвета
    let spots: [CGPoint]
    let owners: [Int]
    let seats: [CGPoint]
    let colors: [UIColor]
    /// подписи этапов «5:00» и конца «✓ 27:40»
    let labels: [UIImage?]
    let done: UIImage?

    init?(_ plan: FriendsFilmPlan) {
        let S = Self.size, shape = plan.catalog.shape(plan.tree), kit = plan.catalog.tree(plan.tree).set
        // ёлка вверху, под ней в конце — стеклянная карточка с QR, названием и приглашением
        let rect = shape.place(in: S, top: 0.04, floor: 0.76)
        let scene = FriendsScene.scene(tree: plan.tree, plan.list, catalog: plan.catalog)
        guard let back = Self.bitmap(), let b = Self.bitmap() else { return nil }
        // в холст кадра заглядывают напрямую: пустой холст должен быть чистым
        Self.wipe(back); Self.wipe(b)
        Self.drawBack(plan, scene, shape: shape, r: rect, in: back)
        guard let backImage = back.makeImage() else { return nil }
        // готовая ёлка
        let ok = Self.with(back) { Self.inScene(rect, back) { Snapshot.scene(scene, plan.catalog, width: rect.width, in: back) } }
        guard ok, let f = back.makeImage() else { return nil }
        // голая ёлка — основа сборки
        Self.paint(backImage, in: b)
        Self.with(b) { Self.inScene(rect, b) { _ = Snapshot.scene(scene.bare, plan.catalog, width: rect.width, in: b) } }

        self.plan = plan
        set = kit
        r = rect
        let steps = FriendsEpisodes.make(count: plan.list.count, seconds: plan.seconds, from: FriendsReel.intro + 0.4, to: FriendsReel.build)
        ep = steps
        bursts = FriendsSalute.bursts(from: FriendsReel.build + 0.25)
        fullPlate = back
        full = UIImage(cgImage: f)
        build = b
        let glowing = Self.lightsLayer(scene, plan.catalog, set: kit, r: rect)
        lights = glowing?.0
        lit = glowing?.1 ?? .zero
        card = Self.endCard(plan, under: f)
        mark = Self.mark(plan.name)
        // 23.12 (владелец): в итоговом ролике мелкого и среднего снега вдвое больше, чем на экране; р9: и всего снега ×2 (внутри flakes)
        let fall = SnowKind.wire(plan.snow)
        snowBack = FilmSnow(kind: fall, width: S.width, more: 2, depth: .back)
        snowFront = FilmSnow(kind: fall, width: S.width, more: 2, depth: .front)
        around = Self.around(shape, rect)
        let m = plan.seats.count
        // последнее место — для вещи без автора: снизу, из-за края
        seats = (0...m).map { i in
            let p = FriendsEpisodes.seat(i < m ? i : -1, of: m)
            return CGPoint(x: p.x * S.width, y: p.y * S.height)
        }
        colors = (0...m).map { Self.color(Self.inks[$0 % Self.inks.count]) }
        owners = plan.list.map { p in p.no.flatMap { plan.seats.firstIndex(of: $0) } ?? m }
        spots = plan.list.map { Self.spot($0, rect) }
        labels = steps.episodes.map { Self.label(FriendsEpisodes.clock($0.clock)) }
        done = Self.label("✓ " + FriendsEpisodes.clock(steps.total))
    }

    /// где вещь садится на ёлку: середина игрушки или середина линии
    private static func spot(_ p: FriendsPlacement, _ r: CGRect) -> CGPoint {
        let w = r.width
        if let i = FriendsScene.item(p) { return CGPoint(x: r.minX + CGFloat(i.x) * w, y: r.minY + CGFloat(i.y) * w / CGFloat(TreeShape.sceneAspect)) }
        if let l = FriendsScene.strand(p) {
            let walk = LineWalk(LinePath.unpack(l.path)), mid = walk.at(walk.length / 2).p
            return CGPoint(x: r.minX + CGFloat(mid.x) * w, y: r.minY + CGFloat(mid.y) * w)
        }
        return CGPoint(x: r.midX, y: r.midY)
    }

    // MARK: кадр

    func frame(_ t: Double, in x: CGContext) {
        Self.with(x) {
            let all = CGRect(origin: .zero, size: Self.size)
            // все линии долетели — их картинки и холст больше не нужны (память iPhone SE)
            if t >= FriendsReel.build, scratch != nil || !sprites.isEmpty { scratch = nil; sprites = [:] }
            if t < FriendsReel.intro {
                base(fullPlate, all, in: x)
                glow(t, strength: 0.35, in: x)
            } else {
                bake(upTo: t)
                // в начале готовая ёлка тает, в конце возвращается целиком; целиком — под ней ничего не видно, она и есть основа
                let cover = FilmPlate.cover(t)
                if FilmPlate.fullBase(t) {
                    base(fullPlate, all, in: x)
                } else {
                    base(build, all, in: x)
                    // места друзей видны, пока собирают
                    let on = min(1, max(0, (t - FriendsReel.intro) / 0.5), max(0, (FriendsReel.build + 0.4 - t) / 0.4))
                    if on > 0 { friends(t, alpha: on, in: x) }
                    flights(t, in: x)
                    if cover.fadeIn > 0 { full.draw(in: all, blendMode: .normal, alpha: CGFloat(cover.fadeIn)) }
                    if cover.back > 0 { full.draw(in: all, blendMode: .normal, alpha: CGFloat(cover.back)) }
                }
                if cover.back > 0 {
                    glow(t, strength: 0.4 + 0.35 * cover.back, in: x)
                    salute(t, in: x)
                }
                stage(t, in: x)
            }
            snow(t, in: x)
            let end = Self.endAlpha(t)
            if let mark, end.mark > 0 { mark.draw(in: Self.markRect(mark), blendMode: .normal, alpha: CGFloat(end.mark)) }
            if let card, end.card > 0 {
                card.draw(in: Self.cardRect.insetBy(dx: -Self.cardShade, dy: -Self.cardShade), blendMode: .normal, alpha: CGFloat(end.card))
            }
        }
    }

    /// р9: задний снег — только вне контура ёлки (будто за ней), передний — по всему кадру, по ёлке и украшениям
    private func snow(_ t: Double, in x: CGContext) {
        x.saveGState()
        x.addPath(around)
        x.clip(using: .evenOdd)
        snowBack.draw(t: t, in: x, size: Self.size)
        x.restoreGState()
        snowFront.draw(t: t, in: x, size: Self.size)
    }

    /// кадр с дырой по контуру ёлки (те же кончики веток, что у живого снега за ёлкой)
    private static func around(_ shape: TreeShape, _ r: CGRect) -> CGPath {
        let p = CGMutablePath()
        let S = size
        p.move(to: .zero); p.addLine(to: CGPoint(x: S.width, y: 0)); p.addLine(to: CGPoint(x: S.width, y: S.height)); p.addLine(to: CGPoint(x: 0, y: S.height))
        p.closeSubpath()
        // отступ 4 точки экрана (как у живого снега) — в пикселях кадра 1080: около 11
        let hole = shape.snowHole(in: r, pad: 11)
        if let first = hole.first, hole.count > 2 {
            p.move(to: first)
            for q in hole.dropFirst() { p.addLine(to: q) }
            p.closeSubpath()
        }
        return p
    }

    /// неподвижная основа во весь кадр: копия памяти холста (тот же формат — те же пиксели, что дало бы рисование);
    /// холст кадра другой — рисуем, как раньше
    private func base(_ plate: CGContext, _ all: CGRect, in x: CGContext) {
        if let s = plate.data, let d = x.data, x.width == plate.width, x.height == plate.height, x.bitsPerPixel == 32, plate.bitsPerPixel == 32,
           x.bitmapInfo.rawValue == plate.bitmapInfo.rawValue {
            FilmPlate.copy(s, rowBytes: plate.bytesPerRow, to: d, rowBytes: x.bytesPerRow, width: plate.width, rows: plate.height)
        } else if let i = plate.makeImage() {
            UIImage(cgImage: i).draw(in: all)
        }
    }

    /// украшения, которые уже долетели, — в основу (один раз)
    private func bake(upTo t: Double) {
        while baked < plan.list.count, ep.starts[baked] + FriendsEpisodes.fly <= t {
            let p = plan.list[baked]
            Self.with(build) { Self.inScene(r, build) { draw(p, in: build) } }
            baked += 1
        }
    }
}
