import SwiftUI

/// Луна на показе: висит слева вверху и чуть покачивается
struct MoonView: View {
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var sway = false

    var body: some View {
        let side = size.width * ShowMoon.side * Lift.scale
        ArtImage(path: ShowMoon.path, points: size.width * ShowMoon.side, lift: true).frame(width: side, height: side)
            .rotationEffect(.degrees(sway ? 4 : (calm ? 0 : -4)), anchor: .top)
            .position(x: size.width * ShowMoon.x, y: size.height * ShowMoon.y)
            .allowsHitTesting(false).accessibilityHidden(true)
            .onAppear {
                guard !calm else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { sway = true }
            }
    }
}
