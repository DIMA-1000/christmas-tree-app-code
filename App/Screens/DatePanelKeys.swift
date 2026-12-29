import SwiftUI

/// Кнопки панели даты: полоска, три выключателя с цифрами, шесть цветов.
/// Сравнивает свои данные: пока панель тянут пальцем или поднимают над клавиатурой, ничего не считается заново
struct DatePanelKeys: View, Equatable {
    enum Key { case today, time, own, reset, color(Int) }

    let date: DateStamp
    let now: Date
    /// набранные цифры своей даты; nil — набора нет
    let draft: String?
    let width: CGFloat
    let theme: Theme
    let tap: (Key) -> Void

    static func == (a: DatePanelKeys, b: DatePanelKeys) -> Bool {
        a.date == b.date && a.now == b.now && a.draft == b.draft && a.width == b.width && a.theme == b.theme
    }

    var body: some View {
        let own = draft != nil || (date.on && date.mode == .custom)
        VStack(spacing: 6) {
            Capsule().fill(theme.ink.opacity(0.3)).frame(width: 40, height: 5).padding(.top, 8).accessibilityHidden(true)
            HStack(alignment: .top, spacing: 6) {
                column("date/panel_date", "date/sw_date", today(.date), date.on && date.mode != .custom, L("date.today"), .today)
                column("date/panel_time", "date/sw_time", String(today(.dateTime).suffix(5)), date.on && date.mode == .dateTime, L("date.time"), .time)
                column("date/panel_date", "date/sw_date", ownText, own, L("date.own"), .own)
                    .overlay(alignment: .bottomTrailing) { reset }
            }
            .padding(.horizontal, 8)
            HStack(spacing: 10) {
                ForEach(0..<DateStamp.colors, id: \.self) { i in
                    DateColorKey(index: i, on: date.color == i, ink: theme.ink) { tap(.color(i)) }.equatable()
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func column(_ panel: String, _ sw: String, _ text: String, _ on: Bool, _ label: String, _ key: Key) -> some View {
        DateColumn(panel: panel, lever: sw, text: text, on: on, label: label, color: date.color, width: (width - 28) / 3) { tap(key) }.equatable()
    }

    private var reset: some View {
        Button { Haptics.tap(); tap(.reset) } label: {
            ArtImage(path: "date/btn_reset", points: 22).frame(width: 22, height: 22).frame(width: 34, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle()).accessibilityLabel(L("date.reset")).offset(x: 10)
    }

    private func today(_ m: DateStamp.Mode) -> String { var d = DateStamp(); d.mode = m; return d.text(now: now) }

    private var ownText: String {
        if let draft {
            let d = Array(draft)
            var s = "'"
            for i in 0..<6 { s += i < d.count ? String(d[i]) : "-"; if i == 1 || i == 3 { s += " " } }
            return s
        }
        guard date.custom != nil else { return today(.date) }
        var d = date
        d.mode = .custom
        return d.text(now: now)
    }
}
