import UIKit
import QuartzCore

/// Снег из CAEmitterLayer. Слой за ёлкой (depth .back) — под маской: там, где ёлка, снега нет; слой спереди (.front) и весь снег (.all) — без маски.
/// Группы покачиваются вразнобой, светящиеся точки мерцают. Касаний не ловит никогда (только картинка, р9).
/// «Уменьшить движение»: снежинок мало, падают медленно, не качаются и не крутятся
final class SnowSheet: UIView {
    private var kind: SnowKind
    /// р9: за ёлкой, спереди или весь
    private let depth: SnowDepth
    private var calm: Bool
    /// энергосбережение или нагрев: снежинок меньше, но снег идёт
    private var lite: Bool
    private var scale: CGFloat
    private var hole: [CGPoint] = []
    private var built = CGSize.zero
    /// всё под маской
    private let box = CALayer()
    private let cut = CALayer()
    private var layers: [CALayer] = []
    /// снег начинается и кончается за краем экрана
    private static let edge: CGFloat = 50
    /// маска рисуется мелко и растягивается: край выреза мягкий
    private static let maskStep: CGFloat = 6
    /// при «Уменьшить движение» снежинок на экране всего
    private static let calmCount = 12.0

    init(kind: SnowKind, calm: Bool, scale: CGFloat, lite: Bool = false, depth: SnowDepth = .all) {
        self.kind = kind
        self.depth = depth
        self.calm = calm
        self.lite = lite
        self.scale = scale
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.addSublayer(box)
        // вырез по ёлке — только у слоя за ёлкой
        if depth == .back { box.mask = cut }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:)") }

    func set(kind k: SnowKind, calm c: Bool, scale s: CGFloat, hole h: [CGPoint], lite l: Bool = false) {
        if k != kind || c != calm || s != scale || l != lite {
            kind = k; calm = c; scale = s; lite = l; built = .zero
            setNeedsLayout()
        }
        if h != hole { hole = h; remask() }
    }

    func clear() {
        layers.forEach { $0.removeFromSuperlayer() }
        layers = []
        built = .zero
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = bounds.size
        guard size != built, size.width > 0, size.height > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        clear()
        built = size
        box.frame = CGRect(origin: .zero, size: size)
        cut.frame = box.frame
        remask()
        let all = kind.flakes(depth), art = all.map(picture)
        // р9 (владелец 24.12): снега всегда много — при энергосбережении и нагреве не меньше. «Уменьшить движение»: всего calmCount на экране,
        // поровну за ёлкой и спереди
        let part = calm ? Self.calmCount * depth.share / all.map(\.count).reduce(0, +) : 1
        // весь снег: три группы обычных снежинок и две — светящихся; слой за ёлкой или спереди: две и одна. У каждой своё покачивание и мерцание
        let (n, m) = depth == .all ? (3, 2) : (2, 1)
        let plain = all.indices.filter { !all[$0].glow }, glow = all.indices.filter { all[$0].glow }
        var groups = (0..<n).map { g in plain.filter { $0 % n == g } }
        groups += (0..<m).map { g in glow.enumerated().filter { $0.offset % m == g }.map(\.element) }
        // передний слой качается шире и в другой такт: слои не идут строем
        let shift = depth == .front ? 2 : 0
        for (g, list) in groups.enumerated() where !list.isEmpty {
            let l = emitter(list.map { (all[$0], art[$0]) }, part: part, size: size)
            if !calm {
                l.add(sway(g + shift), forKey: "sway")
                if g >= n { l.add(twinkle(g - n + shift), forKey: "twinkle") }
            }
            layers.append(l)
            box.addSublayer(l)
        }
        CATransaction.commit()
    }

    /// картинка снежинки ровно того размера, каким она будет на экране; р9: розовый — ярко-розовый, светящийся — с белым гало (SnowArt)
    private func picture(_ f: SnowFlake) -> CGImage? {
        SnowArt.image(f, side: Int((f.points * scale).rounded(.up)))
    }

    private func emitter(_ list: [(SnowFlake, CGImage?)], part: Double, size: CGSize) -> CALayer {
        let path = size.height + Self.edge * 2, e = CAEmitterLayer()
        e.frame = CGRect(origin: .zero, size: size)
        e.emitterShape = .line
        e.emitterPosition = CGPoint(x: size.width / 2, y: -Self.edge)
        // шире экрана: при покачивании у краёв не бывает пусто
        e.emitterSize = CGSize(width: size.width + 60, height: 1)
        // р9: у слоя за ёлкой и слоя спереди одни и те же снежинки — без своего зерна они падали бы точка в точку друг на друга
        e.seed = UInt32.random(in: 1...UInt32.max)
        var longest: CGFloat = 0
        e.emitterCells = list.map { f, img in
            let c = CAEmitterCell(), speed = f.speed * (calm ? 0.45 : 1), slow = speed * 0.82
            c.contents = img
            c.contentsScale = scale
            c.color = UIColor(white: 1, alpha: CGFloat(f.alpha)).cgColor
            // р9: розовый не просвечивает — прозрачность не гуляет
            c.alphaRange = f.vivid ? 0 : 0.08
            c.scale = 1
            c.scaleRange = 0.12
            c.velocity = speed
            c.velocityRange = speed - slow
            // вниз от линии, чуть вкось
            c.emissionLongitude = .pi
            c.emissionRange = calm ? 0 : 0.1
            c.spin = calm ? 0 : f.spin
            c.spinRange = calm ? 0 : f.spin * 1.6
            // живёт, пока самая медленная не уйдёт за нижний край
            c.lifetime = Float(path / slow)
            c.birthRate = Float(f.count * part * Double(speed / path))
            longest = max(longest, path / slow)
            return c
        }
        // снег будто идёт давно: экран полон с первого кадра
        e.beginTime = CACurrentMediaTime() - Double(longest)
        let l = CALayer()
        l.frame = e.frame
        l.addSublayer(e)
        return l
    }

    private func sway(_ g: Int) -> CAAnimation {
        let a = CABasicAnimation(keyPath: "transform.translation.x")
        a.fromValue = CGFloat(-12 - g * 2)
        a.toValue = CGFloat(12 + g * 2)
        a.duration = 3.6 + Double(g) * 0.9
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        a.timeOffset = Double(g) * 2.3
        a.isRemovedOnCompletion = false
        return a
    }

    /// светящиеся точки то ярче, то тише — у двух групп вразнобой
    private func twinkle(_ g: Int) -> CAAnimation {
        let a = CABasicAnimation(keyPath: "opacity")
        // р9: светящийся (блестящий) и розовый не гаснут сильно — свет и цвет видны всегда
        a.fromValue = Float(kind == .sparkle || kind == .pink ? 0.6 : 0.35)
        a.toValue = Float(1)
        a.duration = 1.1 + Double(g) * 0.5
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        a.timeOffset = Double(g) * 0.8
        a.isRemovedOnCompletion = false
        return a
    }

    /// белое везде, кроме контура ёлки
    private func remask() {
        let size = bounds.size
        guard size.width > 0, size.height > 0 else { return }
        // без выреза (слой спереди ёлки, показ, финал) маска не нужна: видеокарте меньше работы
        guard depth == .back, hole.count > 2 else {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            box.mask = nil; cut.contents = nil
            CATransaction.commit()
            return
        }
        if box.mask == nil { box.mask = cut }
        let k = 1 / Self.maskStep, px = CGSize(width: (size.width * k).rounded(.up), height: (size.height * k).rounded(.up))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let img = UIGraphicsImageRenderer(size: px, format: f).image { r in
            let x = r.cgContext, p = CGMutablePath()
            p.move(to: .zero); p.addLine(to: CGPoint(x: px.width, y: 0)); p.addLine(to: CGPoint(x: px.width, y: px.height)); p.addLine(to: CGPoint(x: 0, y: px.height)); p.closeSubpath()
            if let first = hole.first, hole.count > 2 {
                p.move(to: CGPoint(x: first.x * k, y: first.y * k))
                for q in hole.dropFirst() { p.addLine(to: CGPoint(x: q.x * k, y: q.y * k)) }
                p.closeSubpath()
            }
            x.setFillColor(UIColor(white: 1, alpha: 1).cgColor)
            x.addPath(p)
            x.fillPath(using: .evenOdd)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        cut.contents = img.cgImage
        cut.frame = CGRect(origin: .zero, size: size)
        CATransaction.commit()
    }
}
