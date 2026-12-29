import SwiftUI

/// Воздух вокруг ёлки: мягкий переход во весь экран, тот же — в снимке
struct Sky: View {
    let colors: [String]
    var body: some View { LinearGradient(colors: colors.map { Color(hex: UInt32($0, radix: 16) ?? 0xF5F6F8) }, startPoint: .top, endPoint: .bottom) }
}
