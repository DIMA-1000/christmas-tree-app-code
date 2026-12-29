import Foundation

/// 24.12 (владелец): размеры капсулы «Отправить» со значками мессенджеров (ChatKey) — только счёт, проверяется без iPhone (Tests/main.swift).
/// Значок — 40 % высоты капсулы, между значками 3 точки, поля по бокам — 22 % высоты
enum ChatSize {
    static let gap: CGFloat = 3
    static func icon(_ disc: CGFloat) -> CGFloat { (disc * 0.4).rounded() }
    static func pad(_ disc: CGFloat) -> CGFloat { (disc * 0.22).rounded() }

    /// ширина капсулы с n значками
    static func width(_ n: Int, disc: CGFloat) -> CGFloat {
        let k = CGFloat(n)
        return k * icon(disc) + (k - 1) * gap + pad(disc) * 2
    }

    /// сколько из all значков влезает в room: не меньше 3 (и не больше all)
    static func count(_ all: Int, room: CGFloat, disc: CGFloat) -> Int {
        guard all > 3 else { return all }
        return (3...all).last { width($0, disc: disc) <= room } ?? 3
    }
}
