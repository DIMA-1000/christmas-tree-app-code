import SwiftUI
import UIKit
import QuartzCore

/// Мягкий розовый снег первого экрана: розовые снежинки владельца (snow/p01…p16), ярко-розовые (SnowArt), падают медленно и покачиваются.
/// Не нажимается. «Уменьшить движение» — снежинки просто лежат
struct StartSnow: View {
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.displayScale) private var scale

    var body: some View {
        StartSnowLayer(calm: calm, scale: scale)
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct StartSnowLayer: UIViewRepresentable {
    let calm: Bool
    let scale: CGFloat

    func makeUIView(context: Context) -> StartSnowView { StartSnowView(calm: calm, scale: scale) }
    func updateUIView(_ v: StartSnowView, context: Context) { v.set(calm: calm, scale: scale) }
    static func dismantleUIView(_ v: StartSnowView, coordinator: ()) { v.clear() }
}

/// Одна розовая снежинка: картинка, размер в точках, скорость (точек в секунду), сколько сразу на экране, прозрачность
private struct StartFlake {
    let art: String
    let points: CGFloat
    let speed: CGFloat
    let count: Double
    let alpha: Float

    /// около 60 снежинок на экране (р9, владелец 24.12: снега вдвое больше — SnowKind.more); медленнее, чем на ёлке, — первый экран спокойный.
    /// Розовый — насыщенный ярко-розовый и непрозрачный (картинки SnowArt.pink)
    static let all: [StartFlake] = [
        .init(art: "snow/p01", points: 24, speed: 30, count: 2, alpha: 1),
        .init(art: "snow/p02", points: 20, speed: 27, count: 2, alpha: 1),
        .init(art: "snow/p03", points: 20, speed: 26, count: 2, alpha: 1),
        .init(art: "snow/p04", points: 20, speed: 28, count: 2, alpha: 1),
        .init(art: "snow/p05", points: 17, speed: 24, count: 2, alpha: 1),
        .init(art: "snow/p06", points: 17, speed: 24, count: 2, alpha: 1),
        // крупные размытые — будто совсем близко
        .init(art: "snow/p07", points: 36, speed: 40, count: 1, alpha: 0.8),
        .init(art: "snow/p08", points: 32, speed: 38, count: 1, alpha: 0.8),
        .init(art: "snow/p13", points: 40, speed: 44, count: 1, alpha: 0.7),
        // мелкие далёкие и светящиеся точки
        .init(art: "snow/p10", points: 13, speed: 20, count: 3, alpha: 1),
        .init(art: "snow/p11", points: 10, speed: 18, count: 3, alpha: 1),
        .init(art: "snow/p12", points: 10, speed: 18, count: 3, alpha: 1),
        .init(art: "snow/p15", points: 8, speed: 15, count: 3, alpha: 1),
        .init(art: "snow/p16", points: 6, speed: 14, count: 3, alpha: 1),
    ]
}


final class StartSnowView: UIView {
    private var calm: Bool
    private var scale: CGFloat
    private var built = CGSize.zero
    private var layers: [CALayer] = []
    private static let edge: CGFloat = 50

    init(calm: Bool, scale: CGFloat) {
        self.calm = calm
        self.scale = scale
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:)") }

    func set(calm c: Bool, scale s: CGFloat) {
        guard c != calm || s != scale else { return }
        calm = c; scale = s; built = .zero
        setNeedsLayout()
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
        let all = StartFlake.all, art = all.map { SnowArt.pink($0.art, side: Int(($0.points * scale).rounded(.up))) }
        if calm {
            layers = still(all, art, size)
        } else {
            // три группы покачиваются вразнобой — снежинки не ходят строем
            layers = (0..<3).map { g in
                let l = emitter(all.indices.filter { $0 % 3 == g }.map { (all[$0], art[$0]) }, size)
                l.add(sway(g), forKey: "sway")
                return l
            }
        }
        layers.forEach { layer.addSublayer($0) }
        CATransaction.commit()
    }

    private func emitter(_ list: [(StartFlake, CGImage?)], _ size: CGSize) -> CALayer {
        let path = size.height + Self.edge * 2, e = CAEmitterLayer()
        e.frame = CGRect(origin: .zero, size: size)
        e.emitterShape = .line
        e.emitterPosition = CGPoint(x: size.width / 2, y: -Self.edge)
        e.emitterSize = CGSize(width: size.width + 60, height: 1)
        var longest: CGFloat = 0
        e.emitterCells = list.map { f, img in
            let c = CAEmitterCell(), slow = f.speed * 0.8
            c.contents = img
            c.contentsScale = scale
            c.color = UIColor(white: 1, alpha: CGFloat(f.alpha)).cgColor
            c.alphaRange = 0.1
            c.scaleRange = 0.12
            c.velocity = f.speed
            c.velocityRange = f.speed - slow
            c.emissionLongitude = .pi
            c.emissionRange = 0.1
            c.spin = 0.15
            c.spinRange = 0.3
            c.lifetime = Float(path / slow)
            c.birthRate = Float(f.count * SnowKind.more * Double(f.speed / path))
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
        a.duration = 4.2 + Double(g) * 0.9
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        a.timeOffset = Double(g) * 2.3
        a.isRemovedOnCompletion = false
        return a
    }

    /// движение выключено: дюжина снежинок лежит на своих местах
    private func still(_ all: [StartFlake], _ art: [CGImage?], _ size: CGSize) -> [CALayer] {
        (0..<12).map { n in
            let f = all[n % all.count], l = CALayer()
            let x = (Double(n) * 0.618).truncatingRemainder(dividingBy: 1), y = (Double(n) * 0.377 + 0.05).truncatingRemainder(dividingBy: 1)
            l.contents = art[n % all.count]
            l.contentsScale = scale
            l.bounds = CGRect(x: 0, y: 0, width: f.points, height: f.points)
            l.position = CGPoint(x: x * size.width, y: y * size.height)
            l.opacity = f.alpha * 0.8
            return l
        }
    }
}
