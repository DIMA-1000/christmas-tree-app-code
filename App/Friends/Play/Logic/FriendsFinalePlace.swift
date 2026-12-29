import Foundation

/// Финал «С друзьями», 23.12 (владелец): ёлка крупнее — ветки почти до краёв экрана, макушка под вырезом;
/// кнопки под ней в одну строку; слева столбик снега для ролика; справа вверху «i» (что значит каждая кнопка)
extension FriendsLayout {
    /// 24.12 (владелец): внизу одна строка без слов — капсула мессенджеров, «Поделиться», «Сохранить», зелёная «Новая ёлка».
    /// Кружки и высота капсулы: SE 42, mini 44, 15 — 46, Pro Max 52
    var endDisc: CGFloat { small ? 42 : (46 * min(1.15, max(0.95, size.width / 393))).rounded() }
    /// зона касания кнопок внизу
    var endKey: CGFloat { max(44, endDisc + 6) }
    /// середина строки кнопок: над полоской «домой» (на SE — у края)
    var endRow: CGFloat { size.height - max(bottom, small ? 8 : 10) - endKey / 2 }
    /// просвет между видимыми кнопками строки; перед «Новой ёлкой» — шире
    var endGap: CGFloat { small ? 9 : 10 }
    var endNewGap: CGFloat { small ? 14 : 18 }
    /// верх верхушки: сразу под островом (чёлкой), на SE — под строкой часов. Макушка узкая — «‹» и «i» по бокам ей не мешают
    var endCrown: CGFloat { top > 30 ? top - 9 : top + 2 }

    /// ёлка финала: от макушки под вырезом до кнопок, по ширине — почти до краёв (по 3 точки).
    /// Упёрлась в ширину, а сверху остался воздух — чуть выше: на треть этого воздуха
    func endTree(_ s: TreeShape) -> CGRect {
        let floor = endRow - endKey / 2 - 4, r = fit(s, up: endCrown, floor: floor, side: 3)
        let crown = r.minY + CGFloat(Self.crownTop(s)) * r.height, air = crown - endCrown
        return air > 2 ? r.offsetBy(dx: 0, dy: -(air / 3).rounded()) : r
    }

    /// «i» — напротив «‹»; флажок (скрыть или пожаловаться) — левее «i»
    var endInfo: CGPoint { CGPoint(x: size.width - back.x, y: back.y) }
    var endFlag: CGPoint { CGPoint(x: endInfo.x - max(44, backDisc + 6) - 2, y: back.y) }

    /// столбик снега для ролика: под «‹», у левого края, рядом с узкой макушкой
    var endSnowSide: CGFloat { small ? 32 : 38 }
    /// шаг кнопок в капсуле: не меньше 44 — зона касания
    var endSnowStep: CGFloat { max(44, endSnowSide + (small ? 10 : 12)) }
    var endSnowTop: CGFloat { back.y + backDisc / 2 + (small ? 12 : 16) }

    /// место капсулы мессенджеров: ширина экрана без полей, трёх кружков и просветов
    var endChatRoom: CGFloat { size.width - 24 - endDisc * 3 - endGap * 2 - endNewGap }
    /// места кнопок строки (FinaleShareBar): капсула шириной chat, «Поделиться», «Сохранить», зелёная стрелка — по центру
    func endSpots(chat: CGFloat) -> FinaleSpots {
        .row(width: size.width, y: endRow, chat: chat, disc: endDisc, gap: endGap, wide: endNewGap)
    }
}
