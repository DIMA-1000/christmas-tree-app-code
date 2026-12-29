import Foundation

/// Раскладка экрана с друзьями: рамка плиток (ряд сверху, столбик слева с «‹» внизу), ёлка по середине как можно крупнее,
/// справа от неё 7 плиток, снизу стеклянная полоса с 9 кнопками (как в одиночном). Сверху капсул времени и счёта нет (р7).
/// Всё — в точках экрана от его верхнего края (вместе с полосой часов)
struct FriendsLayout: Equatable {
    let size: CGSize
    /// безопасные поля сверху и снизу
    let top: CGFloat
    let bottom: CGFloat

    var small: Bool { size.height <= 667 }

    // MARK: верх
    /// «‹» — тот же круг, что на главном экране (DecorLayout.topDisc)
    var backDisc: CGFloat { DecorLayout.topDisc(size) }
    /// «‹» — там же, где на показе
    var back: CGPoint { CGPoint(x: small ? 31 : 35, y: top + (small ? 25 : 29)) }
    /// время и счёт — справа, на одной высоте с «‹»
    var info: CGPoint { CGPoint(x: size.width - 16, y: back.y) }

    // MARK: полоса украшений — прежняя, только для сервера без свободного выбора (до выкладки); лежит в нижней стеклянной части
    var card: CGFloat { small ? 70 : min(92, (size.width * 0.2).rounded()) }
    var cardGap: CGFloat { small ? 8 : 10 }
    /// поля полосы слева и справа
    var stripPad: CGFloat { 14 }
    /// середина карточек
    var stripY: CGFloat { size.height - max(bottom, small ? 10 : 14) - 4 - card / 2 }
    var strip: CGRect { CGRect(x: 0, y: stripY - card / 2 - 8, width: size.width, height: card + 16) }

    // MARK: ёлка
    /// ширина верхушки в каталоге × крупный размер
    static let crown = 0.17 * DecorScale.big

    /// верх верхушки в долях высоты сцены
    static func crownTop(_ s: TreeShape) -> Double { min(s.tip.y, s.tip.y + TreeShape.topperSeat - crown * TreeShape.sceneAspect) }

    /// сцена 3:5 так, чтобы ёлка от верхушки до подставки встала между up и floor, по ширине — во весь экран
    func fit(_ s: TreeShape, up: CGFloat, floor: CGFloat, side: CGFloat = 8) -> CGRect {
        let wide = (size.width - side * 2) / CGFloat(max(0.1, s.far * s.width) * 2)
        let tall = max(60, floor - up) / CGFloat(s.bottom - Self.crownTop(s)) * CGFloat(TreeShape.sceneAspect)
        let w = min(wide, tall).rounded(.down), h = w / CGFloat(TreeShape.sceneAspect)
        return CGRect(x: (size.width / 2 - CGFloat(s.cx) * w).rounded(), y: (floor - CGFloat(s.bottom) * h).rounded(), width: w, height: h)
    }

    /// 23.12: рамка плиток (ряд сверху, столбик слева); р7: «‹» внизу столбика, правее него снег и подарок; столбик кончается выше стеклянной полосы
    var frame: FriendsFrameLayout { FriendsFrameLayout(size: size, floor: deck.top, backDisc: min(backDisc, small ? 36 : 40)) }

    // MARK: 23.12 стеклянная полоса с 9 кнопками и столбик 7 плиток справа (FriendsControls) — как в одиночном
    var deck: ControlsLayout { ControlsLayout(size: size, solo: false) }
    /// р7 (владелец, сборка 50): капсулы «Осталось … · N/110» и «55/55» сверху нет — столбик плиток справа поднят до их прежнего верха,
    /// вровень с верхом столбика друзей слева
    var railTop: CGFloat { frame.columnTop }
    /// р7 (п.8): низ столбика — примерно вровень с низом столбика друзей слева («‹»), плитки чуть меньше: внизу справа у ёлки пусто
    var rail: ControlsRailLayout { ControlsRailLayout(size: size, top: railTop, bottom: frame.columnBottom, floor: deck.top) }

    /// кнопки и плитки, куда не вешают (FriendsTouch): 1-й столбик слева (плитки друзей и «‹» под ними), 2-й (снег и подарок), плитки справа
    var keep: [CGRect] { [frame.column, frame.keys.insetBy(dx: -2, dy: -2), rail.rail] }

    /// Только занятые места на экране, без широкого пустого поля вокруг них. Область отдачи
    /// игрушки не пересекает их центром; сами картинки могут частично заходить под элементы интерфейса.
    func placementKeep(free: Bool) -> [CGRect] {
        let f = frame
        func box(_ p: CGPoint, _ side: CGFloat) -> CGRect {
            CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)
        }
        let left = (0..<f.down).map { box(f.columnTile($0), f.columnSide) }
        // GlassKey/SceneDisc сохраняют область касания не меньше 44 pt; у снежинок
        // ширина зоны та же (SnowKey). Не размещаем центр игрушки и в этих областях.
        let snowWidth = max(44, f.snowDisc + 6)
        let snowHeight = LeftColumn.plate(disc: f.snowDisc)
        let snow = CGRect(x: f.sceneX - snowWidth / 2, y: f.sceneTop, width: snowWidth, height: snowHeight)
        let gift = CGPoint(x: f.sceneX, y: f.sceneTop + snowHeight + LeftColumn.gap(disc: f.snowDisc) + f.giftSide / 2)
        let controls = [box(f.back, max(44, f.backDisc + 6)), snow, box(gift, max(44, f.giftSide + 6))]
        let rightAndBottom = free
            ? [rail.rail] + DecorGroup.allCases.map { g in
                let p = deck.point(g), w = max(44, max(deck.orbWidth, deck.orb)), h = max(44, deck.orb)
                return CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h)
            } + [deck.tally]
            : [strip]
        return left + controls + rightAndBottom
    }

    /// ёлка, пока украшаем (р7, владелец): ровно по середине экрана, как можно выше и крупнее (TreeFit): верхушка под рядом плиток,
    /// нижние ветки чуть выше стекла; верхняя часть ёлки не под плитками справа, макушка не под снегом и подарком;
    /// нижние ветки могут заходить под иконки слева и плитки справа (там не вешаем)
    func scene(_ s: TreeShape) -> CGRect {
        let floor = deck.top - TreeFit.glassGap, lowF = CGFloat(TreeFit.low(s)), crownF = CGFloat(TreeFit.crown(s))
        let far = CGFloat(max(0.1, s.far * s.width)), up = frame.up
        let tall = max(60, floor - up) / max(0.1, lowF - crownF) * CGFloat(TreeShape.sceneAspect)
        var w = min(tall, (size.width - TreeFit.edge * 2) / (far * 2)).rounded(.down)
        func at(_ w: CGFloat) -> CGRect {
            let h = w / CGFloat(TreeShape.sceneAspect)
            return CGRect(x: size.width / 2 - CGFloat(s.cx) * w, y: (floor - lowF * h).rounded(), width: w, height: h)
        }
        while w > 60, !TreeFit.fits(s, at(w), size: size, keep: treeKeep, soft: treeSoft) { w -= 1 }
        return at(w)
    }
    /// для размера ёлки: верхние ветки не под плитками справа; плитки друзей лежат поверх веток — не мешают;
    /// столбик снега и подарка — «мягкий»: его обходит только макушка
    var treeKeep: [CGRect] { [rail.rail] }
    var treeSoft: [CGRect] { [frame.keys.insetBy(dx: -2, dy: -2)] }

    /// число «55/55» (FriendsCounter): 22, на SE 19, на узком SE 17 — для нижней панели
    var counterFont: CGFloat { size.width < 350 ? 17 : small ? 19 : 22 }

    // MARK: финал
    /// две строки компактных кнопок внизу
    var keyHeight: CGFloat { 44 }
    var keysY: (CGFloat, CGFloat) {
        let low = size.height - max(bottom, 12) - 4 - keyHeight / 2
        return (low - keyHeight - 6, low)
    }
    /// ёлка финала: от «‹» до кнопок
    func finale(_ s: TreeShape) -> CGRect { fit(s, up: back.y + backDisc / 2 - 6, floor: keysY.0 - keyHeight / 2 - 14, side: 14) }

    /// из точек экрана — в доли сцены
    static func unit(_ p: CGPoint, in r: CGRect) -> (x: Double, y: Double) {
        (Double((p.x - r.minX) / max(1, r.width)), Double((p.y - r.minY) / max(1, r.height)))
    }
}
