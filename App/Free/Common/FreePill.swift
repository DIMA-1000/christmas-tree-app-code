import SwiftUI

/// Кнопка-пилюля страниц
struct FreePill: View {
    let title: String
    let icon: String
    var light = false
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 15, weight: .bold))
                Text(title).font(FreeInk.font(15)).lineLimit(1)
            }
            .foregroundStyle(light ? FreeInk.text : .white)
            .padding(.horizontal, 16).frame(minHeight: 40)
            .background(Capsule().fill(light ? Color.white.opacity(0.85) : FreeInk.wine))
            .overlay(Capsule().strokeBorder(light ? FreeInk.text.opacity(0.12) : .white.opacity(0.6), lineWidth: 1))
            .frame(minHeight: 44).contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}
