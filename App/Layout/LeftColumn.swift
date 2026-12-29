import CoreGraphics

/// Столбик снега и фона — один и тот же в одиночном режиме и «С друзьями» (владелец 23.12, вечер): сверху плашка из 5 кнопок снега
/// как в «Живых обоях» (розовый, блестящий, белый, синий, без снега), под ней подарок с цифрой фона — чуть крупнее снежинок.
/// р8 (владелец 24.12): в обоих режимах столбик ровно шириной «‹» — плашка снега с полями и подарок (disc(width:), friendsDisc, friendsGift). Раскладки: DecorLayout (одиночный: под «‹») и FriendsFrameLayout («С друзьями»: второй столбик правее
/// плиток друзей); вид — SceneColumn
enum LeftColumn {
    /// «С друзьями», р8 (владелец 24.12): столбик снега ровно шириной «‹» на всех iPhone — плашка снега с полями и подарок
    static func friendsDisc(back: CGFloat) -> CGFloat { disc(width: back) }
    static func friendsGift(back: CGFloat, small: Bool) -> CGFloat { back }
    /// прежняя ширина столбика одиночного режима (32 / 28): финал и шторка «i»; на главном экране столбик шириной «‹» (DecorLayout.sceneSide)
    static func side(small: Bool) -> CGFloat { small ? 28 : 32 }
    /// видимый кружок снежинки у столбика ширины side (прежний одиночный размер; финал и шторка «i»)
    static func disc(_ side: CGFloat) -> CGFloat { (side / 1.15).rounded() }
    /// р8 (владелец 24.12): кружок снежинки, при котором плашка снега вместе с полями ровно ширины w (ширина «‹»)
    static func disc(width w: CGFloat) -> CGFloat {
        var d = (w - 4).rounded(.down)
        while d > 1, d + pad(disc: d) * 2 > w { d -= 1 }
        return d
    }
    /// поля плашки сверху и снизу и просвет между кнопками — от кружка снежинки d
    static func pad(disc d: CGFloat) -> CGFloat { max(2, (d * 0.05).rounded()) }
    static func pad(_ side: CGFloat) -> CGFloat { pad(disc: disc(side)) }
    /// шаг кнопок снега в плашке (как в «Живых обоях»: кружок + небольшой просвет)
    static func pitch(disc d: CGFloat) -> CGFloat { d + pad(disc: d) }
    static func pitch(_ side: CGFloat) -> CGFloat { pitch(disc: disc(side)) }
    /// плашка снега: 5 кнопок
    static let snowCount = 5
    static func plate(disc d: CGFloat) -> CGFloat { pitch(disc: d) * CGFloat(snowCount) + pad(disc: d) * 2 }
    static func plate(_ side: CGFloat) -> CGFloat { plate(disc: disc(side)) }
    /// ширина плашки
    static func plateWidth(disc d: CGFloat) -> CGFloat { d + pad(disc: d) * 2 }
    static func plateWidth(_ side: CGFloat) -> CGFloat { plateWidth(disc: disc(side)) }
    /// просвет между плашкой снега и подарком
    static func gap(disc d: CGFloat) -> CGFloat { (d * 0.2).rounded() }
    static func gap(_ side: CGFloat) -> CGFloat { gap(disc: disc(side)) }
    /// видимая высота столбика: плашка снега, просвет, подарок со стороной gift
    static func height(disc d: CGFloat, gift: CGFloat) -> CGFloat { plate(disc: d) + gap(disc: d) + gift }
    static func height(_ side: CGFloat) -> CGFloat { height(disc: disc(side), gift: side) }
    /// просвет от низа «‹» до столбика
    static func below(small: Bool) -> CGFloat { small ? 6 : 8 }
}
