import SwiftUI

/// Плашка посередине на матовом стекле: приложение куплено, всё открыто. Уходит от касания или сама
struct OwnedNote: View {
    let title: String
    let theme: Theme
    let close: () -> Void

    private static let green = Color(red: 0.56, green: 0.86, blue: 0.60)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()
            VStack(spacing: 7) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 32, weight: .semibold)).foregroundStyle(Self.green)
                Text(title).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(theme.ink)
                Text(L("own.text")).font(.system(size: 14)).foregroundStyle(theme.ink.opacity(0.82))
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 22).padding(.vertical, 18).frame(maxWidth: 290)
            .background {
                shape.fill(.ultraThinMaterial).overlay(shape.fill(Color(hex: 0x3A3148).opacity(0.72)))
            }
            .overlay(shape.strokeBorder(.white.opacity(0.28), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
            .padding(.horizontal, 30)
        }
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("owned.note")
        .task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if !Task.isCancelled { close() }
        }
        .transition(.opacity)
    }
}
