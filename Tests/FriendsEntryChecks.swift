import Foundation

/// р10: вход по коду без «Войти» — пятая цифра сразу входит, второй вход не запускается, после ошибки цифры остаются
func friendsEntryChecks(_ check: (Bool, String) -> Void) {
    check(FriendsEntryRule.ready("58213", busy: false), "вход: пять цифр — сразу проверка и вход")
    check(!FriendsEntryRule.ready("5821", busy: false) && !FriendsEntryRule.ready("", busy: false), "вход: меньше пяти цифр — ждём")
    check(!FriendsEntryRule.ready("58213", busy: true), "вход: уже входим — второй вход не запускается")
    check(FriendsEntryRule.retry(after: .offline) && [FriendsError.notFound, .full, .closed, .wait, .server].allSatisfy { !FriendsEntryRule.retry(after: $0) },
          "вход: «Повторить» только без сети, остальное — надпись")
}
