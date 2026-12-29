import SwiftUI

/// «Новая ёлка» (владелец 23.12): зелёная круглая кнопка с круговой стрелкой, без слова — на главный экран (FinaleShareBar)
struct NewTreeKey: View {
    var disc: CGFloat = 40
    let action: () -> Void

    static let green = LinearGradient(colors: [Color(hex: 0x6FD08C), Color(hex: 0x2F9A58)], startPoint: .top, endPoint: .bottom)

    var body: some View {
        Button { Haptics.tap(); action() } label: { Self.face(disc) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(L("finale.restart"))
            .accessibilityIdentifier("finale.restart")
    }

    /// сам кружок — и для окна «i»
    static func face(_ disc: CGFloat) -> some View {
        Image(systemName: "arrow.counterclockwise")
            .font(.system(size: disc * 0.46, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: disc, height: disc)
            .background { Circle().fill(green) }
            .overlay { Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1) }
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
            .frame(width: max(44, disc + 6), height: max(44, disc + 6))
            .contentShape(Circle())
    }
}

/// Снег итогового ролика: розовый, блестящий, белый, синий — те же кнопки на тёмной капсуле, что на экране украшения (SnowFace),
/// но свой выбор только для ролика и экрана финала: общий выбор снега (SnowChoice) и то, что видят друзья, не меняются.
/// Тот же снег второй раз — снять выбор (без снега)
struct FinaleSnowColumn: View {
    let layout: FriendsLayout
    let chosen: SnowKind?
    let choose: (SnowKind?) -> Void

    /// все виды снега по порядку, как на кнопках снега
    static var kinds: [SnowKind] { SnowKind.allCases }

    var body: some View {
        let lo = layout, d = lo.endSnowSide, st = lo.endSnowStep, n = CGFloat(Self.kinds.count)
        VStack(spacing: 0) {
            ForEach(Self.kinds, id: \.self) { k in
                Button { Haptics.tap(); choose(k == chosen ? nil : k) } label: {
                    SnowFace(kind: k, on: k == chosen, side: d)
                        .frame(width: d, height: d)
                        .frame(width: max(d + 6, 44), height: st)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(L(k.label))
                .accessibilityIdentifier("finale." + k.label)
                .accessibilityAddTraits(k == chosen ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
        .frame(width: d + 14)
        .background {
            Capsule().fill(.black.opacity(0.46))
                .overlay { Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 0.8) }
        }
        .animation(.easeOut(duration: 0.22), value: chosen)
        .environment(\.layoutDirection, .leftToRight)
        .position(x: lo.back.x, y: lo.endSnowTop + (st * n + 8) / 2)
        .frame(width: lo.size.width, height: lo.size.height, alignment: .topLeading)
    }
}
