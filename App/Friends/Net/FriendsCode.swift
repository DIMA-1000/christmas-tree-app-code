import Foundation

/// Код ёлки: пять цифр. Достаётся из набранного, из вставленного сообщения и из ссылки
enum FriendsCode {
    static func link(_ code: String) -> String { "https://\(FriendsRules.host)/\(code)" }

    /// такой код сервер не выдаёт: четвёрки нет, первая не 0. «Нет такой ёлки» — сразу, без запроса
    static func possible(_ code: String) -> Bool {
        code.count == FriendsRules.codeLength && !code.contains("4") && !code.hasPrefix("0") && digits(code) == code
    }

    /// «58 213»: так читают вслух
    static func spaced(_ code: String) -> String {
        guard code.count == FriendsRules.codeLength else { return code }
        return code.prefix(2) + " " + code.dropFirst(2)
    }

    /// набрали или вставили: цифры любой письменности; вставили сообщение целиком — код из ссылки или отдельно стоящие пять цифр
    static func clean(_ text: String) -> String {
        let plain = String(text.map { c in c.wholeNumberValue.flatMap { (0...9).contains($0) ? Character(String($0)) : nil } ?? c })
        if plain.count > FriendsRules.codeLength + 1 {
            for rule in [NSRegularExpression.escapedPattern(for: FriendsRules.host) + "/([0-9]{5})(?![0-9])", "(?<![0-9])([0-9]{2} ?[0-9]{3})(?![0-9])"] {
                if let c = first(rule, plain) { return c }
            }
        }
        return String(digits(plain).prefix(FriendsRules.codeLength))
    }

    /// https://friends.example.invalid/58213 или christmas-tree://t/58213
    static func of(_ url: URL) -> String? {
        let parts = url.path.split(separator: "/").map(String.init), scheme = url.scheme?.lowercased(), host = url.host?.lowercased()
        guard scheme == "christmas-tree" && host == "t" || scheme == "https" && host == FriendsRules.host else { return nil }
        guard let c = parts.first, c.count == FriendsRules.codeLength, digits(c) == c else { return nil }
        return c
    }

    private static func digits(_ s: String) -> String { s.filter { ("0"..."9").contains($0) } }

    private static func first(_ rule: String, _ s: String) -> String? {
        guard let r = try? NSRegularExpression(pattern: rule), let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let at = Range(m.range(at: 1), in: s) else { return nil }
        return digits(String(s[at]))
    }
}
