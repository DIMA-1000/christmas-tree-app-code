import UIKit

/// Свет одной лампочки: широкий мягкий круг и яркая середина
struct Halo {
    private let soft: CGGradient?
    private let bright: CGGradient?

    /// boost — сила света: цветные лампочки ярче, белые мягче
    init(_ hex: String, boost: CGFloat = 1) {
        let c = BulbTone.rgb(hex), k = BulbTone.core(hex)
        let color = UIColor(red: CGFloat(c.r), green: CGFloat(c.g), blue: CGFloat(c.b), alpha: 1)
        soft = Self.gradient(color, min(1, 0.75 * boost))
        // р8 (24.12): у красных, синих и малиновых середина светлее — горящая лампочка заметно ярче погасшей
        bright = Self.gradient(UIColor(red: CGFloat(k.r), green: CGFloat(k.g), blue: CGFloat(k.b), alpha: 1), min(1, 0.55 * boost))
    }

    /// белый и почти белый свет — мягче, зелёный, жёлтый и другие цвета — ярче (решение владельца 22.12), красный, синий, малиновый — ещё чуть ярче (24.12)
    static func boost(_ hex: String) -> CGFloat { CGFloat(BulbTone.boost(hex)) }

    func wide(_ c: CGPoint, radius: CGFloat, in x: CGContext) { Self.draw(soft, c, radius, x) }
    func core(_ c: CGPoint, radius: CGFloat, in x: CGContext) { Self.draw(bright, c, radius, x) }

    private static func gradient(_ c: UIColor, _ power: CGFloat) -> CGGradient? {
        let stops = [c.withAlphaComponent(power).cgColor, c.withAlphaComponent(power * 0.35).cgColor, c.withAlphaComponent(0).cgColor]
        return CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops as CFArray, locations: [0, 0.45, 1])
    }

    private static func draw(_ g: CGGradient?, _ c: CGPoint, _ radius: CGFloat, _ x: CGContext) {
        guard let g, radius > 0 else { return }
        x.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: radius, options: [])
    }
}
