import SwiftUI

/// «9:16» — картинка для сторис. Такой же стеклянный кружок, как у соседних кнопок
struct StoryKey: View {
    var disc: CGFloat = 36
    /// картинка рисуется
    let busy: Bool
    let action: () -> Void

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Text("9:16").font(.system(size: disc * 0.31, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                .frame(width: disc, height: disc)
                .glassDisc(dark: true, flat: false)
                .frame(width: max(44, disc + 6), height: max(44, disc + 6))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .opacity(busy ? 0.5 : 1).disabled(busy)
        .accessibilityIdentifier("share.story")
    }
}
