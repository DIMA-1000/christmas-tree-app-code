import Foundation

/// 24.12 (владелец): места кнопок внизу готовой ёлки (FinaleShareBar) — середины видимых кнопок.
/// Только счёт: проверяется без iPhone (Tests/main.swift), раскладку даёт экран (FriendsLayout.endSpots, DecorLayout.showSpots)
struct FinaleSpots: Equatable {
    /// «Отправить»: капсула со значками мессенджеров
    var send: CGPoint
    /// «Поделиться» — меню iPhone
    var share: CGPoint
    /// «Сохранить» в Фото
    var save: CGPoint
    /// зелёная круговая стрелка — на главный экран (только финал «С друзьями»)
    var restart: CGPoint?

    /// одной строкой по центру экрана: капсула шириной chat, «Поделиться», «Сохранить», стрелка.
    /// Видимые просветы — gap, перед стрелкой — wide
    static func row(width: CGFloat, y: CGFloat, chat: CGFloat, disc: CGFloat, gap: CGFloat, wide: CGFloat) -> FinaleSpots {
        let all = chat + disc * 3 + gap * 2 + wide
        let x0 = ((width - all) / 2).rounded()
        let share = x0 + chat + gap, save = share + disc + gap, restart = save + disc + wide
        return FinaleSpots(send: CGPoint(x: x0 + chat / 2, y: y), share: CGPoint(x: share + disc / 2, y: y),
                           save: CGPoint(x: save + disc / 2, y: y), restart: CGPoint(x: restart + disc / 2, y: y))
    }

    /// видимые рамки: капсула, «Поделиться», «Сохранить», стрелка (если есть) — для проверок и отчёта
    func frames(chat: CGFloat, disc: CGFloat) -> [CGRect] {
        let c = [share, save] + (restart.map { [$0] } ?? [])
        return [CGRect(x: send.x - chat / 2, y: send.y - disc / 2, width: chat, height: disc)]
            + c.map { CGRect(x: $0.x - disc / 2, y: $0.y - disc / 2, width: disc, height: disc) }
    }
}
