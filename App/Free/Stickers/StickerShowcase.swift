import SwiftUI

/// Примеры «до → после» и кнопка выбора фото
struct StickerShowcase: View {
    let pick: () -> Void
    @State private var page = 0
    private let middle = ["shiba", "2"]

    var body: some View {
        GeometryReader { g in
            let h = max(76, min((g.size.width - 28) * 0.5, (g.size.height - 48 - 52 - 60) / 3)), w = h * 2
            VStack(spacing: 12) {
                example("1", w, h)
                ZStack(alignment: .bottom) {
                    example(middle[page], w, h).id(page).transition(.opacity)
                    HStack(spacing: 7) {
                        ForEach(0..<middle.count, id: \.self) { i in Circle().fill(FreeInk.text.opacity(page == i ? 0.75 : 0.25)).frame(width: 8, height: 8) }
                    }
                    .offset(y: 13)
                }
                .simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { v in
                    let n = middle.count
                    withAnimation(.easeInOut(duration: 0.3)) { page = LoopMath.wrap(page + (v.translation.width < 0 ? 1 : -1), n) }
                })
                .padding(.bottom, 8)
                FreePill(title: L("free.pick"), icon: "plus", action: pick)
                example("3", w, h)
            }
            .frame(maxWidth: .infinity).padding(.top, 48)
        }
    }

    private func example(_ i: String, _ w: CGFloat, _ h: CGFloat) -> some View {
        Button { Haptics.tap(); pick() } label: {
            ArtImage(path: "free/ex/" + i, points: w).frame(width: w, height: h)
                .clipShape(RoundedRectangle(cornerRadius: 18)).shadow(color: .black.opacity(0.18), radius: 7, y: 3)
        }
        .buttonStyle(PressStyle()).accessibilityLabel(L("free.pick"))
    }
}
