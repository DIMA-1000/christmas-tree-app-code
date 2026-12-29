import SwiftUI

/// Плитка бесплатного приложения: картинка и подпись
struct FreeTile: View, Equatable {
    let art: String
    let title: String
    let size: CGSize

    private static let shade = Color(red: 0.15, green: 0.3, blue: 0.5).opacity(0.18)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous), side = min(size.width * 0.5, size.height - 66)
        VStack(spacing: 6) {
            ArtImage(path: "free/" + art, points: side).frame(width: side, height: side)
                .shadow(color: Self.shade, radius: 3, y: 2)
            Text(title).font(FreeInk.font(14, .semibold)).foregroundStyle(Color(red: 0.16, green: 0.24, blue: 0.36))
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.93).frame(height: 36)
        }
        .padding(.horizontal, 10).frame(width: size.width, height: size.height)
        .background(shape.fill(Color(red: 0.94, green: 0.96, blue: 0.98).opacity(0.86)))
        .overlay(shape.strokeBorder(.white.opacity(0.9), lineWidth: 1))
        .shadow(color: Self.shade, radius: 8, y: 4)
    }
}
