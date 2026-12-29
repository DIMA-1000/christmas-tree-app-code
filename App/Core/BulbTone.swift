import Foundation

/// Цвет света лампочки (р8, владелец 24.12: «красная гирлянда тоже должна мигать и переливаться»).
/// Красный, синий и малиновый свет на зелёной ёлке почти не меняет яркость: горящая и погасшая лампочка выглядели одинаково,
/// гирлянда казалась статичной. У таких «глубоких» цветов погасшая лампочка темнее, свет чуть сильнее,
/// а середина горящей — светлее (раскалённая нить): мигание и волна видны так же, как у белых и жёлтых
enum BulbTone {
    /// цвет из «FF2D29» — доли 0…1; неверная запись — тёплый белый
    static func rgb(_ hex: String) -> (r: Double, g: Double, b: Double) {
        let v = UInt32(hex, radix: 16) ?? 0xFFE0A0
        return (Double((v >> 16) & 255) / 255, Double((v >> 8) & 255) / 255, Double(v & 255) / 255)
    }

    /// яркость цвета для глаза
    static func luma(_ c: (r: Double, g: Double, b: Double)) -> Double { 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }

    /// насыщенность: 0 — белый или серый, 1 — чистый цвет
    static func saturation(_ c: (r: Double, g: Double, b: Double)) -> Double {
        let hi = max(c.r, c.g, c.b), lo = min(c.r, c.g, c.b)
        return hi <= 0 ? 0 : (hi - lo) / hi
    }

    /// насыщенный и тёмный для глаза цвет: красный, синий, малиновый
    static func deep(_ hex: String) -> Bool {
        let c = rgb(hex)
        return saturation(c) >= 0.5 && luma(c) < 0.5
    }

    /// сила света: белый и почти белый — мягче, цветные — ярче (владелец 22.12), красные и синие — ещё чуть ярче (24.12)
    static func boost(_ hex: String) -> Double {
        if deep(hex) { return 1.4 }
        return saturation(rgb(hex)) < 0.5 ? 0.78 : 1.25
    }

    /// во сколько раз медленнее мигает лампочка: красные, синие, малиновые — медленно и плавно переливаются
    /// из тёмного в раскалённый (владелец 24.12: «медленное мигание, прикольное, с переливами»)
    static func pace(_ hex: String) -> Double { deep(hex) ? 1.6 : 1 }

    /// насколько середина горящей глубокой лампочки светлее её цвета (0 — тот же цвет, 1 — белая)
    static let hot = 0.45

    /// цвет яркой середины горящей лампочки
    static func core(_ hex: String) -> (r: Double, g: Double, b: Double) {
        let c = rgb(hex)
        guard deep(hex) else { return c }
        return (c.r + (1 - c.r) * hot, c.g + (1 - c.g) * hot, c.b + (1 - c.b) * hot)
    }

    /// насколько затемнена погасшая лампочка этого цвета при общем затемнении dark
    static func shade(_ hex: String, _ dark: Double) -> Double {
        guard dark > 0 else { return 0 }
        return deep(hex) ? min(0.62, dark * 1.6) : dark
    }

    /// примерно на сколько ярче для глаза становится лампочка за один круг мигания (0…1):
    /// погасшая — её цвет, затемнённый shade; горящая — поверх слой света с прозрачностью low…high
    static func flash(_ hex: String, dark: Double, low: Double, high: Double) -> Double {
        let c = rgb(hex), k = core(hex), p = 0.55 * boost(hex)
        let lit = luma((min(1, c.r + k.r * p), min(1, c.g + k.g * p), min(1, c.b + k.b * p)))
        let off = luma(c) * (1 - shade(hex, dark))
        return (lit - off) * (high - low)
    }
}
