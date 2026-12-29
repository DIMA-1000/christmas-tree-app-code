import Foundation

/// р10 (владелец 24.12): вход по коду без кнопки «Войти». Без интерфейса: проверяется в Tests (FriendsEntryChecks)
enum FriendsEntryRule {
    /// набраны все пять цифр и вход ещё не идёт — сразу проверить код и войти
    static func ready(_ code: String, busy: Bool) -> Bool { !busy && code.count == FriendsRules.codeLength }
    /// без сети после трёх попыток — ещё кнопка «Повторить»; остальные ошибки — только надпись, цифры остаются
    static func retry(after e: FriendsError) -> Bool { e == .offline }
}
