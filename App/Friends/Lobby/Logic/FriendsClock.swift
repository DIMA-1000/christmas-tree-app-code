import Foundation

/// Сколько осталось, словами часов: «4:59» и «09:41». Время приходит с сервера: пустое, отрицательное или безумно большое
/// не роняет приложение (Int(_:) от бесконечности или числа больше Int — вылет), а показывается как 0:00 или до 99:59
enum FriendsClock {
    /// целые секунды, округление вверх; не меньше 0 и не больше 99:59
    static func seconds(_ ms: Double) -> Int {
        guard ms.isFinite, ms > 0 else { return 0 }
        return Int(min(ms / 1000, 5999).rounded(.up))
    }

    /// 4:59
    static func minutes(_ ms: Double) -> String {
        let s = seconds(ms)
        return String(format: "%lld:%02lld", s / 60, s % 60)
    }

    /// 09:41
    static func text(_ ms: Double) -> String {
        let s = seconds(ms)
        return String(format: "%02lld:%02lld", s / 60, s % 60)
    }
}
