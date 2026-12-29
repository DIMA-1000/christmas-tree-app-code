import Foundation

/// 23.12 (владелец): рамка плиток «С друзьями» — ряд сверху и столбик слева, в 1 мм от края экрана (ряд может уйти под вырез).
/// р7 (владелец, сборка 50): плитки ряда сверху прежние (64, на SE 36), иконки столбика слева на 10 % меньше; столбик поднят прямо под ряд,
/// «‹» — в самом низу столбика. 2-й столбик правее плиток — плашка 5 кнопок снега и под ней подарок с цифрой фона, размером с «‹»
/// (на SE ровно, на больших iPhone примерно: LeftColumn.friendsDisc / friendsGift). Всё — в точках экрана от его верхнего края
struct FriendsFrameLayout: Equatable {
    let size: CGSize
    /// столбик кончается выше этой точки (верх нижней полосы)
    let floor: CGFloat
    /// диаметр «‹»
    let backDisc: CGFloat

    var small: Bool { size.height <= 667 }
    /// 1 мм от края экрана
    var edge: CGFloat { 6 }
    /// плитка ряда сверху: владелец 23.12 вечер — на больших iPhone вдвое крупнее прежних 32, на SE на 30 % больше прежних 28. р7: ряд как есть
    var tile: CGFloat { small ? 36 : 64 }
    var gap: CGFloat { small ? 4 : 6 }
    var step: CGFloat { tile + gap }

    // MARK: ряд сверху

    var across: Int { max(1, Int((size.width - edge * 2 + gap) / step)) }
    /// ряд растянут ровно от края до края
    private var rowStep: CGFloat { across > 1 ? (size.width - edge * 2 - tile) / CGFloat(across - 1) : 0 }
    func rowTile(_ i: Int) -> CGPoint { CGPoint(x: edge + tile / 2 + CGFloat(i) * rowStep, y: edge + tile / 2) }
    var rowBottom: CGFloat { edge + tile }

    // MARK: 1-й столбик слева: плитки друзей, под ними «‹»

    /// р7: иконки столбика на 10 % меньше плиток ряда (58, на SE 32)
    var columnSide: CGFloat { (tile * 0.9).rounded() }
    var columnStep: CGFloat { columnSide + gap }
    var columnX: CGFloat { edge + columnSide / 2 }
    /// плитки столбика — сразу под рядом (р7: столбик поднят, «‹» сверху больше нет)
    var columnTop: CGFloat { rowBottom + gap * 2 }
    /// под столбиком у пола оставлено место двух прежних плиток (владелец 23.12): там лежат нижние ветки
    static let dropped = 2
    /// просвет от последней плитки до «‹»
    var backGap: CGFloat { gap * 2 }
    var down: Int {
        let limit = floor - 4 - CGFloat(Self.dropped) * step
        return max(0, Int((limit - columnTop - backGap - backDisc + gap) / columnStep))
    }
    func columnTile(_ i: Int) -> CGPoint { CGPoint(x: columnX, y: columnTop + columnSide / 2 + CGFloat(i) * columnStep) }
    /// «‹» — в самом низу столбика, посередине его
    var back: CGPoint {
        let last = down > 0 ? columnTile(down - 1).y + columnSide / 2 : columnTop - backGap
        return CGPoint(x: columnX, y: last + backGap + backDisc / 2)
    }
    /// низ 1-го столбика (низ «‹») — по нему низ столбика игрушек справа
    var columnBottom: CGFloat { back.y + backDisc / 2 }
    /// место 1-го столбика (плитки и «‹»): сюда не вешают
    var column: CGRect { CGRect(x: 0, y: columnTop, width: edge + max(columnSide, backDisc) + 2, height: columnBottom - columnTop) }

    // MARK: 2-й столбик: снег и подарок — правее плиток, верх по верху столбика (у макушки, где ёлка узкая)

    /// кружок снежинки и сторона подарка: размер «‹»
    var snowDisc: CGFloat { LeftColumn.friendsDisc(back: backDisc) }
    var giftSide: CGFloat { LeftColumn.friendsGift(back: backDisc, small: small) }
    /// ширина видимого столбика: плашка снега или подарок
    var sceneSide: CGFloat { max(LeftColumn.plateWidth(disc: snowDisc), giftSide) }
    /// просвет между 1-м и 2-м столбиком
    var columnGap: CGFloat { small ? 5 : 6 }
    var sceneX: CGFloat { edge + columnSide + columnGap + sceneSide / 2 }
    var sceneTop: CGFloat { columnTop }
    var sceneHeight: CGFloat { LeftColumn.height(disc: snowDisc, gift: giftSide) }
    /// видимое место столбика снега и подарка: украшения сюда не вешаются (кнопки выше ёлки и ловят касания сами)
    var keys: CGRect { CGRect(x: sceneX - sceneSide / 2, y: sceneTop, width: sceneSide, height: sceneHeight) }

    /// все плитки рамки по порядку: ряд слева направо, потом столбик сверху вниз
    var count: Int { across + down }
    func tile(_ n: Int) -> CGPoint { n < across ? rowTile(n) : columnTile(n - across) }

    /// ёлке оставить: слева — ширина 1-го столбика (2-й, снег и подарок, стоит у макушки и над нижними ветками может лежать поверх
    /// кончиков — там не вешаем), сверху — ряд
    var side: CGFloat { edge + columnSide + 6 }
    var up: CGFloat { rowBottom + 6 }

    /// что на плитке n: каждая третья — картинка ёлки; друзья — на пустых, поровну по всей рамке
    enum Fill: Equatable { case empty, picture(Int), friend(Int) }

    static func fills(count: Int, friends: Int) -> [Fill] {
        var out = (0..<count).map { $0 % 3 == 2 ? Fill.picture($0 / 3) : .empty }
        let empty = out.indices.filter { out[$0] == .empty }, pictures = out.indices.filter { out[$0] != .empty }
        // владелец 23.12: друзья — сначала поровну на пустые плитки; не хватает — картинки ёлок уступают место людям; лишние не показаны
        let n = min(friends, count)
        guard n > 0 else { return out }
        if n <= empty.count {
            for k in 0..<n { out[empty[k * empty.count / n]] = .friend(k) }
        } else {
            let extra = n - empty.count
            let spots = (empty + (0..<extra).map { pictures[$0 * pictures.count / extra] }).sorted()
            for (k, i) in spots.enumerated() { out[i] = .friend(k) }
        }
        return out
    }

    /// номер на плитке друга по порядку входа: 1, 2, 3, 5… — без цифры 4 (в Японии и Корее несчастливая)
    static func label(_ k: Int) -> String {
        var n = 0, left = k
        repeat { n += 1; if !String(n).contains("4") { left -= 1 } } while left >= 0
        return String(n)
    }
}
