import SwiftUI

/// 23.12 (владелец): рамка плиток — ряд сверху и столбик слева. Пустые — тёмно-серые, неяркие; каждая третья — картинка ёлки
/// Картинки ёлок приложения меняются раз в минуту. Друзья садятся на пустые плитки поровну: зелёная ёлочка с номером
/// на заметно более тёмной плитке. Иконки не стеклянные. Касаний рамка не ловит. р7: иконки столбика слева на 10 % меньше ряда
struct FriendsFrame: View {
    let layout: FriendsFrameLayout
    /// номера друзей по порядку входа; в одиночном режиме — пусто
    let members: [Int]
    /// мой номер — тонкий розовый край
    var me: Int?

    /// Пять обычных ёлок приложения, изображения из Res/trees.
    static let pictures: [String] = ["modern", "retro", "white", "candy", "pinksnow"].map(ArtPath.tree)

    var body: some View {
        let lo = layout, fills = FriendsFrameLayout.fills(count: lo.count, friends: members.count)
        TimelineView(.periodic(from: .now, by: 60)) { t in
            let turn = Int(t.date.timeIntervalSince1970 / 60)
            ZStack(alignment: .topLeading) {
                ForEach(0..<fills.count, id: \.self) { n in
                    cell(fills[n], side: n < lo.across ? lo.tile : lo.columnSide, turn: turn).position(lo.tile(n))
                }
            }
            .frame(width: lo.size.width, height: lo.size.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// side — ряд сверху прежний, иконки столбика слева на 10 % меньше (р7)
    @ViewBuilder private func cell(_ f: FriendsFrameLayout.Fill, side: CGFloat, turn: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.24, style: .continuous)
        switch f {
        case .empty:
            shape.fill(Color(white: 0.17).opacity(0.78)).frame(width: side, height: side)
        case .picture(let k):
            let list = Self.pictures, path = list[(k + turn) % list.count], cut = path.hasPrefix("trees/")
            ZStack {
                shape.fill(Color(white: 0.13).opacity(0.85))
                ArtImage(path: path, points: side * (cut ? 0.9 : 1), fill: !cut, lane: .strip, hold: true)
                    .frame(width: side * (cut ? 0.9 : 1), height: side * (cut ? 0.9 : 1))
            }
            .frame(width: side, height: side)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.1), lineWidth: 0.5))
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.6), value: path)
        case .friend(let k):
            let no = k < members.count ? members[k] : k + 1
            ZStack {
                shape.fill(Color.black.opacity(0.72))
                ArtImage(path: ArtPath.tree("modern"), points: side * 0.86, lane: .strip, hold: true)
                    .frame(width: side * 0.86, height: side * 0.86)
                Text(FriendsFrameLayout.label(k))
                    // не мельче 13 pt (владелец: без мелких букв); на SE плитка 28 — было 11,8
                    .font(.system(size: max(13, side * 0.45), weight: .heavy, design: .rounded)).monospacedDigit()
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.9), radius: 1.5, y: 0.5)
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .offset(y: side * 0.08)
            }
            .frame(width: side, height: side)
            .clipShape(shape)
            .overlay(shape.strokeBorder(no == me ? Theme.pink.opacity(0.95) : .white.opacity(0.08), lineWidth: no == me ? 1.4 : 0.5))
            .transition(.scale(scale: 0.5).combined(with: .opacity))
        }
    }
}
