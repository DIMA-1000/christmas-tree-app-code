import Foundation

/// р8 (владелец 24.12): красный ✕ «закрыть ёлку» на блоке «Украшаем с друзьями» первого экрана — сроки и размеры.
/// Без интерфейса: проверяется в Tests (CloseHoldChecks)
enum CloseHold {
    /// подпись «Закрыть ёлку» горит после появления первого экрана, с
    static let label: Double = 3
    /// удержание до закрытия, с
    static let hold: Double = 2
    /// подсказка «Нажмите и удерживайте…» после короткого нажатия, с
    static let hint: Double = 2.6

    /// крестик виден: есть незаконченная ёлка (комната, украшают или состояние ещё не пришло)
    static func shown(joined: Bool, finished: Bool) -> Bool { joined && !finished }

    /// диаметр красного кружка; k — крупность первого экрана (SE ≈ 0.93, iPhone 17 Pro Max ≈ 1.08)
    static func disc(_ k: CGFloat) -> CGFloat { (40 * max(0.9, min(1.08, k))).rounded() }
    /// кольцо удержания вокруг кружка: зазор от кружка и толщина
    static let ringGap: CGFloat = 2.5
    static let ringLine: CGFloat = 3
    /// наружный радиус кольца
    static func ring(_ k: CGFloat) -> CGFloat { disc(k) / 2 + ringGap + ringLine / 2 }
    /// отступ кружка от наружного края блока: кружок сидит в углу на стеклянном крае; кольцо удержания
    /// целиком внутри скруглённого угла блока (corner — радиус угла, WideGlass.radius)
    static func inset(rim: CGFloat, k: CGFloat, corner: CGFloat = 30) -> CGFloat {
        let center = max(ring(k), corner * (1 - 0.5.squareRoot()) + ring(k) * 0.5.squareRoot())
        return max((rim * 0.35).rounded(), (center - disc(k) / 2).rounded(.up))
    }
    /// насколько кружок заходит в тёмную середину блока сверху
    static func reach(rim: CGFloat, k: CGFloat) -> CGFloat { inset(rim: rim, k: k) + disc(k) - rim }
    /// кольцо внутри скруглённого угла блока и его краёв
    static func inside(rim: CGFloat, k: CGFloat, corner: CGFloat = 30) -> Bool {
        let c = inset(rim: rim, k: k, corner: corner) + disc(k) / 2, r = ring(k)
        guard c >= r else { return false }
        let near = c - r * 0.5.squareRoot()
        return near >= corner || (corner - near) * 2.0.squareRoot() <= corner + 0.01
    }
    /// поле касания вокруг кружка — не меньше 44 pt
    static func touch(_ k: CGFloat) -> CGFloat { max(44, disc(k) + 8) }

    /// доля удержания 0…1 по прошедшему времени; пустое время — 0
    static func progress(_ t: Double) -> Double {
        guard t.isFinite, t > 0 else { return 0 }
        return min(1, t / hold)
    }

    /// что видно рядом с крестиком
    enum Note: Equatable {
        case none, label, hint
    }
    /// отпустили палец: удержание не дошло до конца — подсказка, дошло — ничего (ёлка закрыта)
    static func released(fired: Bool) -> Note { fired ? .none : .hint }
}
