import Foundation

/// Случайный номер установки: 32 знака. Появляется при первом входе в ёлку с друзьями, ни с телефоном, ни с человеком не связан,
/// стирается вместе с приложением и через «удалить все данные»
enum FriendsDevice {
    private static let key = "friends.dev"

    /// номер, если он уже был
    static var known: String? { UserDefaults.standard.string(forKey: key) }

    static func current() -> String {
        if let known { return known }
        let n = (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
        UserDefaults.standard.set(n, forKey: key)
        return n
    }
}
