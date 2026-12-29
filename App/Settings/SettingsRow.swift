import SwiftUI

/// Строка шестерёнки. Сравнивает только то, что видно: соседняя строка раскрылась — эта не перестраивается
struct SettingsRow: View, Equatable {
    let symbol: String
    let title: String
    var value: String?
    /// стрелка справа: раскрыто или нет; nil — стрелки нет
    var turn: Bool?
    var red = false
    /// куплено: зелёная галочка
    var good = false
    /// высота строки
    var tall: CGFloat = 40
    let theme: Theme
    let action: () -> Void

    static func == (a: SettingsRow, b: SettingsRow) -> Bool {
        a.symbol == b.symbol && a.title == b.title && a.value == b.value && a.turn == b.turn && a.red == b.red && a.good == b.good && a.tall == b.tall && a.theme == b.theme
    }

    private static let green = Color(red: 0.56, green: 0.86, blue: 0.60)
    private var tint: Color { good ? Self.green : red ? theme.remove : theme.mark }

    var body: some View {
        Button { Haptics.tap(); withAnimation(.easeInOut(duration: 0.22)) { action() } } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(tint).frame(width: 26, height: 26)
                    .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(red ? theme.remove : theme.ink).lineLimit(3).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if let value { Text(value).font(.footnote).foregroundStyle(theme.soft).lineLimit(3).multilineTextAlignment(.trailing) }
                if let turn { Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.soft).rotationEffect(.degrees(turn ? 180 : 0)) }
            }
            .padding(.horizontal, 14).frame(minHeight: tall).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
