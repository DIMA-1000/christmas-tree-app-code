import SwiftUI

/// Голубое поле с плюсом «Выбрать фото»
struct PickField: View {
    let loading: Bool
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color(red: 0.55, green: 0.76, blue: 0.95)).overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                        .shadow(color: Color(red: 0.2, green: 0.4, blue: 0.7).opacity(0.25), radius: 5, y: 2)
                    if loading { ProgressView().tint(.white) } else { Image(systemName: "plus").font(.system(size: 22, weight: .bold)).foregroundStyle(.white) }
                }
                .frame(width: 48, height: 48)
                Text(L("free.pick")).font(FreeInk.font(15)).foregroundStyle(Color(red: 0.16, green: 0.32, blue: 0.55)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(red: 0.80, green: 0.90, blue: 0.98).opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.95), style: StrokeStyle(lineWidth: 2.5, dash: [10, 8]))))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("free.pick")
    }
}
