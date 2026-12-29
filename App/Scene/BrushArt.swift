import UIKit

/// Кисти рисовалки Тихой камеры (VKDrawRender): радуга с блёстками, неон, сердечки, наклейки
enum BrushArt {
    /// палитра Тихой камеры: розовый, красный, золото, мята, небо, лаванда, жемчужно-белый
    static let colors: [UIColor] = [
        UIColor(red: 1.0, green: 0.42, blue: 0.76, alpha: 1), UIColor(red: 1.0, green: 0.27, blue: 0.38, alpha: 1),
        UIColor(red: 1.0, green: 0.80, blue: 0.36, alpha: 1), UIColor(red: 0.36, green: 0.92, blue: 0.74, alpha: 1),
        UIColor(red: 0.42, green: 0.74, blue: 1.0, alpha: 1), UIColor(red: 0.74, green: 0.54, blue: 1.0, alpha: 1),
        UIColor(red: 1.0, green: 0.97, blue: 0.94, alpha: 1),
    ]

    static func icon(_ b: Brush) -> String {
        switch b {
        case .rainbow: return "draw/b_rainbow"
        default: return "draw/" + b.rawValue
        }
    }

    /// светлее к белому на k (0…1) — сердцевина неона
    static func lighter(_ c: UIColor, _ k: CGFloat) -> UIColor {
        var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
        guard c.getRed(&r, green: &g, blue: &b, alpha: &a) else { return .white }
        return UIColor(red: r + (1 - r) * k, green: g + (1 - g) * k, blue: b + (1 - b) * k, alpha: 1)
    }
}
