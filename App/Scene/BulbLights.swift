import QuartzCore
import SwiftUI
import UIKit

/// Горящие лампочки поверх погасших. Каждая — готовая маленькая картинка, мигание — только её прозрачность:
/// всё ведёт видеокарта, приложение между кадрами ничего не считает. Все гирлянды идут по одним часам
struct BulbLights: View {
    struct Line { let walk: LineWalk; let entry: Catalog.Entry }

    let lines: [Line]
    let set: String
    let width: CGFloat
    /// рамка холста, на котором лежит провод: места лампочек считаются от неё
    let box: CGRect
    let level: LightLevel
    @ObservedObject private var choice = LightChoice.shared
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.windless) private var windless
    @Environment(\.displayScale) private var scale

    var body: some View {
        if box.width > 0, box.height > 0 {
            BulbLayer(lines: lines, set: set, width: width, origin: box.origin, level: level, mode: choice.mode, moving: !calm && !windless, scale: scale)
                .frame(width: box.width, height: box.height)
                .offset(x: box.minX, y: box.minY)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

private struct BulbLayer: UIViewRepresentable {
    let lines: [BulbLights.Line]
    let set: String
    let width: CGFloat
    let origin: CGPoint
    let level: LightLevel
    let mode: LightMode
    let moving: Bool
    let scale: CGFloat

    func makeUIView(context: Context) -> BulbView { BulbView() }

    func updateUIView(_ v: BulbView, context: Context) {
        v.show(StrandArt.lamps(lines.map { ($0.walk, $0.entry) }, set: set, width: width, origin: origin, level: level, scale: scale), level: level, mode: mode, moving: moving)
    }

    static func dismantleUIView(_ v: BulbView, coordinator: ()) { v.clear() }
}

/// Одна горящая лампочка: картинка со светом и место на холсте
struct Lamp: Equatable {
    let n: Int
    let image: CGImage
    let side: CGFloat
    let anchor: CGPoint
    let at: CGPoint
    let angle: CGFloat
    /// во сколько раз медленнее круг мигания (BulbTone.pace)
    var pace: Double = 1

    static func == (a: Lamp, b: Lamp) -> Bool { a.n == b.n && a.image === b.image && a.side == b.side && a.anchor == b.anchor && a.at == b.at && a.angle == b.angle && a.pace == b.pace }
}

final class BulbView: UIView {
    private var lamps: [Lamp] = []
    private var bulbs: [CALayer] = []
    private var level = LightLevel.home
    private var mode = LightMode.turns
    private var moving = false

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:)") }

    func show(_ list: [Lamp], level l: LightLevel, mode m: LightMode, moving go: Bool) {
        let fresh = list != lamps
        guard fresh || l != level || m != mode || go != moving else { return }
        level = l; mode = m; moving = go
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if fresh { build(list) }
        run()
        CATransaction.commit()
    }

    func clear() {
        bulbs.forEach { $0.removeFromSuperlayer() }
        bulbs = []; lamps = []
    }

    /// вернулись на экран — мигание идёт дальше
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, !bulbs.isEmpty { run() }
    }

    private func build(_ list: [Lamp]) {
        clear()
        lamps = list
        bulbs = list.map { p in
            let b = CALayer()
            b.contents = p.image
            b.bounds = CGRect(x: 0, y: 0, width: p.side, height: p.side)
            b.anchorPoint = p.anchor
            b.position = p.at
            b.transform = CATransform3DMakeRotation(p.angle, 0, 0, 1)
            layer.addSublayer(b)
            return b
        }
    }

    private func run() {
        let r = level.range(mode), now = CACurrentMediaTime()
        let curve = mode.curve(low: r.low, high: r.high).map { NSNumber(value: $0) }
        for (b, p) in zip(bulbs, lamps) {
            // красные, синие, малиновые — медленнее: плавно переливаются из тёмного в раскалённый
            let circle = mode.period * p.pace
            b.removeAnimation(forKey: "blink")
            // не мигает: горит ровно
            b.opacity = Float(r.high)
            guard moving else { continue }
            let a = CAKeyframeAnimation(keyPath: "opacity")
            a.values = curve
            a.duration = circle
            a.repeatCount = .infinity
            a.isRemovedOnCompletion = false
            // общие часы: повешенная позже гирлянда мигает в такт с остальными
            a.timeOffset = (now + mode.start(p.n) * circle).truncatingRemainder(dividingBy: circle)
            // плавному свету хватает 30 кадров: телефон не греется
            a.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            b.add(a, forKey: "blink")
        }
    }
}

/// Готовые картинки горящих лампочек; в памяти только недавние
enum LampStore {
    private static let limit = 24
    private static let lock = NSLock()
    private static var kept: [(key: String, image: CGImage)] = []
    private static let guarded: Void = MemoryGuard.add { _ in clear() }

    static func clear() {
        lock.lock(); defer { lock.unlock() }
        kept = []
    }

    static func image(_ key: String, _ make: () -> CGImage?) -> CGImage? {
        _ = guarded
        lock.lock()
        if let i = kept.firstIndex(where: { $0.key == key }) {
            let one = kept.remove(at: i)
            kept.append(one)
            lock.unlock()
            return one.image
        }
        lock.unlock()
        guard let c = make() else { return nil }
        lock.lock(); defer { lock.unlock() }
        kept.append((key, c))
        if kept.count > limit { kept.removeFirst(kept.count - limit) }
        return c
    }
}

extension StrandArt {
    /// лампочки всех линий: где висит каждая и какой картинкой светит
    static func lamps(_ lines: [(LineWalk, Catalog.Entry)], set: String, width: CGFloat, origin: CGPoint, level: LightLevel, scale: CGFloat) -> [Lamp] {
        guard width > 0, scale > 0 else { return [] }
        var out: [Lamp] = []
        for (walk, e) in lines {
            guard let l = e.light, l.bulbs.count == 3, l.step > 0, walk.length > 0 else { continue }
            let unit = CGFloat(StrandSpec.bulbSize / l.step)
            let kinds = l.bulbs.enumerated().map { i, b in lamp(e.id, i, b, set: set, size: CGSize(width: CGFloat(b.w) * unit * width, height: CGFloat(b.h) * unit * width), level: level, scale: scale) }
            let n = StrandSpec.bulbs(walk.length)
            for i in 0..<n {
                guard let k = kinds[i % 3] else { continue }
                let b = l.bulbs[i % 3], at = walk.at(StrandSpec.position(i, count: n, length: walk.length))
                let w = CGFloat(b.w) * unit * width, h = CGFloat(b.h) * unit * width
                // точка подвеса внутри картинки
                let anchor = CGPoint(x: 0.5 - w * (0.5 - CGFloat(b.ax)) / k.side, y: 0.5 - h * (0.5 - CGFloat(b.ay)) / k.side)
                out.append(Lamp(n: i, image: k.image, side: k.side, anchor: anchor, at: CGPoint(x: CGFloat(at.p.x) * width - origin.x, y: CGFloat(at.p.y) * width - origin.y), angle: CGFloat(StrandSpec.tilt(at.angle)), pace: BulbTone.pace(b.c)))
            }
        }
        return out
    }

    private static func lamp(_ id: String, _ i: Int, _ b: Catalog.Bulb, set: String, size: CGSize, level: LightLevel, scale: CGFloat) -> (image: CGImage, side: CGFloat)? {
        let big = max(size.width, size.height), side = (big * 2 * CGFloat(level.wash ?? level.halo)).rounded(.up)
        guard big > 0 else { return nil }
        // свет мягкий: двойной чёткости ему хватает
        let px = min(scale, 2), path = ArtPath.bulb(id, i, set: set)
        let c = LampStore.image("\(path)|\(side)|\(px)|\(level.rawValue)|b3") {
            guard let cg = ArtStore.shared.decode(path, side: ArtStore.step(big * px), keep: false)?.cgImage else { return nil }
            let f = UIGraphicsImageRendererFormat()
            f.scale = px; f.opaque = false; f.preferredRange = .standard
            return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { ctx in
                let x = ctx.cgContext
                x.interpolationQuality = .high
                x.translateBy(x: side / 2, y: side / 2)
                x.scaleBy(x: 1, y: -1)
                shining(cg, CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height), halo: Halo(b.c, boost: Halo.boost(b.c)), level: level, in: x)
            }.cgImage
        }
        return c.map { ($0, side) }
    }

    /// горящая лампочка: отсвет на ветках, мягкий круг, сама лампочка и яркая середина
    private static func shining(_ cg: CGImage, _ box: CGRect, halo: Halo, level: LightLevel, in x: CGContext) {
        let c = CGPoint(x: box.midX, y: box.midY), side = max(box.width, box.height)
        if let w = level.wash {
            x.setAlpha(0.45)
            halo.wide(c, radius: side * CGFloat(w), in: x)
            x.setAlpha(1)
        }
        halo.wide(c, radius: side * CGFloat(level.halo), in: x)
        x.draw(cg, in: box)
        x.setBlendMode(.plusLighter)
        halo.core(c, radius: side * 0.6, in: x)
        if level == .show { halo.core(c, radius: side * 0.42, in: x) }
        x.setBlendMode(.normal)
    }
}
