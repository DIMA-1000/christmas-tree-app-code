import Foundation

/// 23.12: вход для фона и снега (агент scene). Создатель ёлки с друзьями поменял фон или снег — сервер запомнит, итоговый ролик у всех
/// будет с ними. Кто не создатель или вне ёлки — ничего не происходит. snow: pink, shiny, white, none; back: номер фона (0 — обычный)
enum FriendsLookReport {
    @MainActor static func report(back: Int, snow: String) {
        FriendsStore.shared.setLook(FriendsLook(back: max(0, back), snow: snow))
    }
}
