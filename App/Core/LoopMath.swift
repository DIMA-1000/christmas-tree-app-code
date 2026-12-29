import Foundation

/// Математика ленты справа (механика ленты фильтров Тихой камеры): одно число — позиция в карточках, лента по кругу
enum LoopMath {
    static func wrap(_ j: Int, _ n: Int) -> Int { n > 0 ? ((j % n) + n) % n : 0 }

    /// видимые места: какие целые номера рисовать при позиции pos (сверху) и visible карточках
    static func window(pos: Double, visible: Int) -> ClosedRange<Int> {
        let a = Int(pos.rounded(.down))
        return (a - 1)...(a + visible + 1)
    }

    /// куда встать, когда палец отпустил: бросок уводит на одну карточку дальше, медленное движение — на ближайшую
    static func landing(pos: Double, start: Double, velocity: Double) -> Double {
        let near = pos.rounded()
        guard abs(velocity) > 1.2 else { return near }
        // палец уже увёл ленту далеко — к следующей по ходу, иначе — ровно на одну от начала
        let next = velocity > 0 ? pos.rounded(.up) : pos.rounded(.down)
        let one = start + (velocity > 0 ? 1 : -1)
        return velocity > 0 ? max(next, one) : min(next, one)
    }

    /// кривая Эрмита: стартует со скоростью пальца, приходит с нулём, без перелёта
    static func glide(from: Double, to: Double, velocity: Double, duration: Double, at s: Double) -> Double {
        let d = to - from
        var m = velocity * d > 0 ? velocity * duration : 0
        let cap = 2.4 * abs(d)
        if abs(m) > cap { m = m > 0 ? cap : -cap }
        let k = min(1, max(0, s)), k2 = k * k, k3 = k2 * k
        return (2 * k3 - 3 * k2 + 1) * from + (k3 - 2 * k2 + k) * m + (3 * k2 - 2 * k3) * to
    }

    static func glideTime(_ distance: Double) -> Double { min(0.5, max(0.24, 0.2 + 0.06 * abs(distance))) }
}
