import SwiftUI

/// Компактная кнопка с текстом: ширина по надписи
struct TextKey: View {
    let title: String
    var filled = false
    let theme: Theme
    /// короткая надпись в одну строку (кнопка покупки)
    var oneLine = false
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(oneLine ? 1 : 2).multilineTextAlignment(.center)
                // не мельче 13
                .minimumScaleFactor(0.87)
                .foregroundStyle(filled ? theme.onAccent : theme.ink)
                .padding(.horizontal, 16).frame(minHeight: 36)
                .background(Capsule().fill(filled ? theme.accent : theme.key))
                .overlay { if !filled { Capsule().strokeBorder(theme.ink.opacity(0.14), lineWidth: 1) } }
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}
