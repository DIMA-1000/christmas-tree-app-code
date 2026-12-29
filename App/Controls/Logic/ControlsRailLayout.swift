import CoreGraphics

/// Столбик 7 плиток справа от ёлки для «С друзьями» (23.12, владелец): та же лента, что в одиночном (DecorLayout.rail),
/// выбранная — посередине (четвёртая) в розовой рамке. Считается от полосы по высоте: top — верх столбика друзей слева (под рядом плиток),
/// bottom — низ столбика друзей слева (р7, п.8: столбик поднят до самого верха, плитки чуть меньше, две нижние ячейки у ёлки свободны)
struct ControlsRailLayout: Equatable {
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat
    /// верх стеклянной полосы: под столбиком всегда остаются свободными две ячейки (р7, п.8). nil — не учитывать
    var floor: CGFloat? = nil

    static let visible = 7
    /// рамка на четвёртой плитке (счёт с нуля)
    static let frameRow = 3
    /// р7 (п.9): розовая рамка выбранной вдвое толще прежней (3)
    static let ring: CGFloat = 6

    var small: Bool { size.height <= 667 }
    var gap: CGFloat { small ? 4 : 5 }
    /// полоса птички над первой и под последней плиткой
    var peek: CGFloat { small ? 15 : 18 }
    /// 1 мм до края экрана
    var right: CGFloat { 6 }
    /// плитка: столько, чтобы 7 штук встали от top до bottom; не крупнее прежней (0,168 ширины) и не мельче 44 (на SE) / 0,135 ширины —
    /// там, где по высоте совсем тесно, столбик чуть заходит ниже bottom. Но до floor под ним всегда две свободные ячейки:
    /// на SE крупно (320×568) из-за этого плитка 38 (не мельче 36)
    var card: CGFloat {
        let n = CGFloat(Self.visible)
        let fit = ((bottom - top - 8 - peek * 2 - gap * (n - 1)) / n).rounded(.down)
        let least = small ? 44 : (size.width * 0.135).rounded()
        let card = max(least, min((size.width * 0.168).rounded(), fit))
        guard let floor else { return card }
        let free = ((floor - top - peek * 2 - gap * (n + 1)) / (n + 2)).rounded(.down)
        return max(36, min(card, free))
    }
    var height: CGFloat { CGFloat(Self.visible) * card + CGFloat(Self.visible - 1) * gap + peek * 2 }
    /// место ленты: прижата вправо, по высоте — к самому верху свободной полосы (над столбиком ничего нет)
    var rail: CGRect {
        let w = max(44, card + 8)
        return CGRect(x: size.width - right + 4 - w, y: top.rounded(), width: w, height: height)
    }
    /// левый край плиток: ёлке правее заходить нельзя
    var left: CGFloat { size.width - right - card }
    /// середина плитки в рамке (сюда улетает несомое, если его не повесили)
    var framePoint: CGPoint { CGPoint(x: rail.midX, y: rail.minY + peek + CGFloat(Self.frameRow) * (card + gap) + card / 2) }
}
