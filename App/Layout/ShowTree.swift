import CoreGraphics

/// Показ одиночного режима, 23.12 (владелец): ёлка-результат крупнее — ветки почти до краёв экрана, чуть выше;
/// внизу «Сохранить», мессенджеры, затвор, «Поделиться» (24.12); справа вверху «i»
extension DecorLayout {
    /// ёлка показа: верхушка под вырезом (на SE — под часами), подставка над кнопками, по ширине — по 3 точки от краёв.
    /// Упёрлась в ширину, а сверху остался воздух — поднимается на треть этого воздуха
    func showTree(_ shape: TreeShape) -> CGRect {
        let up = small ? top + 2 : top - 9, low = showPoint.y - max(shutter, showDisc) / 2 - (small ? 8 : 12), h0 = scene.width / 0.6
        let half = max(0.1, CGFloat(shape.far * shape.width))
        let crown = CGFloat(crownTop(shape, Self.crownWidth)), foot = CGFloat(shape.bottom)
        let k = min((size.width - 6) / (half * 2 * scene.width), (low - up) / ((foot - crown) * h0))
        let w = scene.width * k, h = w / 0.6
        let r = CGRect(x: size.width / 2 - CGFloat(shape.cx) * w, y: low - foot * h, width: w, height: h)
        let air = r.minY + crown * h - up
        return air > 2 ? r.offsetBy(dx: 0, dy: -(air / 3).rounded()) : r
    }

    /// «Поделиться» — справа от затвора, близко к нему
    var showNear: CGFloat { shutter / 2 + showDisc / 2 + (small ? 10 : 14) }

    /// 24.12 (владелец): строка показа без слов. «Сохранить» (стрелка вниз) — у левого края, напротив подарка;
    /// между ним и затвором посередине — капсула мессенджеров на 3 значка; «Поделиться» (стрелка вверх) — справа от затвора
    var showSave: CGPoint { CGPoint(x: margin + showDisc / 2, y: showPoint.y) }
    var showChat: CGPoint { CGPoint(x: ((margin + showDisc) + (size.width / 2 - shutter / 2)) / 2, y: showPoint.y) }
    var showShare: CGPoint { CGPoint(x: size.width / 2 + showNear, y: showPoint.y) }
    /// места кнопок показа (FinaleShareBar): тот же низ, что в финале «С друзьями», но вокруг затвора и без зелёной стрелки
    func showSpots(chat: CGFloat) -> FinaleSpots { FinaleSpots(send: showChat, share: showShare, save: showSave) }

    /// «i» — напротив «‹» показа
    var showInfo: CGPoint { CGPoint(x: size.width - (small ? 31 : 35), y: top + (small ? 25 : 29)) }
}
