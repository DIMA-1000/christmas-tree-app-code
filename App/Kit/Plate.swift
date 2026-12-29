import SwiftUI

/// Маленькая плашка «Сохранено»
struct Plate: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
            .multilineTextAlignment(.center).lineLimit(3)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Color.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}
