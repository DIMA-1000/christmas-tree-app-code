import SwiftUI

/// Фон первого экрана: четыре ёлки 2×2, между ними тонкий тёмный шов. Сверху чуть темнее — часы и заряд читаются
struct StartCollage: View {
    let size: CGSize
    static let trees = ["start/t1", "start/t2", "start/t3", "start/t4"]

    var body: some View {
        let line: CGFloat = 2, w = (size.width - line) / 2, h = (size.height - line) / 2
        VStack(spacing: line) {
            HStack(spacing: line) { cell(Self.trees[0], w, h); cell(Self.trees[1], w, h) }
            HStack(spacing: line) { cell(Self.trees[2], w, h); cell(Self.trees[3], w, h) }
        }
        .frame(width: size.width, height: size.height)
        .background(Color(hex: 0x0B0A10))
        .overlay(alignment: .top) {
            LinearGradient(colors: [.black.opacity(0.42), .clear], startPoint: .top, endPoint: .bottom).frame(height: 130)
        }
        .overlay(Color.black.opacity(0.08))
        // порядок ёлок не зеркалится и на арабском, и на иврите
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func cell(_ path: String, _ w: CGFloat, _ h: CGFloat) -> some View {
        ArtImage(path: path, points: max(w, h), fill: true, stay: true)
            .frame(width: w, height: h).clipped()
    }
}
