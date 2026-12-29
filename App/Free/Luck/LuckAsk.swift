import SwiftUI

/// День рождения числом ГГГГММДД: уехали в другой часовой пояс — дата и знак те же
enum LuckDay {
    private static var calendar: Calendar { Calendar(identifier: .gregorian) }
    static func number(_ d: Date) -> Int { let c = calendar.dateComponents([.year, .month, .day], from: d); return (c.year ?? 2000) * 10_000 + (c.month ?? 1) * 100 + (c.day ?? 1) }
    /// полдень этого дня в нынешнем поясе
    static func date(_ n: Int) -> Date { calendar.date(from: DateComponents(year: n / 10_000, month: n / 100 % 100, day: n % 100, hour: 12)) ?? Date() }
}

/// Вопрос о дате рождения (для пары — две даты). Пока барабан крутят, перестраивается только эта плашка
struct LuckAsk: View {
    let match: Bool
    /// отдаёт обе даты числами ГГГГММДД
    let done: (Int, Int) -> Void
    @State private var a: Date
    @State private var b: Date

    private static let start = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2000, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 946_684_800)

    /// 0 — дату ещё не вводили
    init(match: Bool, birth: Int, partner: Int, done: @escaping (Int, Int) -> Void) {
        self.match = match
        self.done = done
        _a = State(initialValue: birth == 0 ? Self.start : LuckDay.date(birth))
        _b = State(initialValue: partner == 0 ? Self.start : LuckDay.date(partner))
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(L(match ? "luck.askPair" : "luck.ask")).font(FreeInk.font(19, .heavy)).foregroundStyle(FreeInk.title).multilineTextAlignment(.center)
            row(L("luck.you"), $a)
            if match { row(L("luck.partner"), $b) }
            FreePill(title: L("luck.go"), icon: "moon.fill") { done(LuckDay.number(a), LuckDay.number(b)) }
        }
        .padding(18).frame(maxWidth: .infinity).freePlate()
    }

    private func row(_ label: String, _ d: Binding<Date>) -> some View {
        HStack(spacing: 5) {
            Text(label).font(FreeInk.font(14, .semibold)).foregroundStyle(FreeInk.text).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 2)
            DatePicker("", selection: d, in: ...Date(), displayedComponents: .date).labelsHidden().datePickerStyle(.compact)
                .environment(\.calendar, Calendar(identifier: .gregorian)).environment(\.locale, Locale(identifier: Lang.shared.current.id))
            Text(Luck.glyphs[Luck.sign(d.wrappedValue)]).font(.system(size: 22)).frame(width: 30)
        }
        .padding(.horizontal, 12).padding(.vertical, 6).background(.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
