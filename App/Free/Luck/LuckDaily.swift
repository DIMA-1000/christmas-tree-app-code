import SwiftUI

/// Предсказание на день: знак, фраза, звёзды, число и цвет дня
struct LuckDaily: View {
    let day: Luck.Day

    private static let colors: [Color] = [
        Color(red: 1.0, green: 0.35, blue: 0.42), Color(red: 1.0, green: 0.79, blue: 0.30), Color(red: 0.25, green: 0.85, blue: 0.78), Color(red: 0.81, green: 0.84, blue: 0.90),
        Color(red: 1.0, green: 0.56, blue: 0.77), Color(red: 0.65, green: 0.55, blue: 1.0), Color(red: 0.37, green: 0.84, blue: 0.54), Color(red: 0.36, green: 0.55, blue: 1.0),
        Color(red: 1.0, green: 0.60, blue: 0.30), Color(red: 0.98, green: 0.98, blue: 0.98), Color(red: 0.78, green: 0.71, blue: 1.0), Color(red: 1.0, green: 0.69, blue: 0.60),
    ]

    var body: some View {
        VStack(spacing: 12) {
            head
            Text(L("luck.day.\(day.phrase)")).font(FreeInk.font(17)).foregroundStyle(FreeInk.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
            VStack(spacing: 8) {
                LuckStars(icon: "heart.fill", title: L("luck.love"), count: day.love)
                LuckStars(icon: "briefcase.fill", title: L("luck.work"), count: day.work)
                LuckStars(icon: "banknote.fill", title: L("luck.money"), count: day.money)
            }
            HStack(spacing: 10) {
                LuckChip(title: L("luck.num")) { Text("\(day.number)").font(FreeInk.font(22, .heavy)).foregroundStyle(FreeInk.wine) }
                LuckChip(title: L("luck.color")) {
                    HStack(spacing: 6) {
                        Circle().fill(Self.colors[day.color]).frame(width: 18, height: 18).overlay(Circle().stroke(.black.opacity(0.15), lineWidth: 1))
                        Text(L("luck.col.\(day.color)")).font(FreeInk.font(15, .heavy)).foregroundStyle(FreeInk.text).lineLimit(2).minimumScaleFactor(0.87).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: 27)
                }
            }
        }
    }

    /// сегодня по григорианскому календарю, каким бы ни был календарь телефона
    private static var today: String {
        var s = Date.FormatStyle.dateTime.day().month(.wide).locale(Locale(identifier: Lang.shared.current.id))
        s.calendar = Calendar(identifier: .gregorian)
        return Date().formatted(s)
    }

    private var head: some View {
        HStack(spacing: 10) {
            Text(Luck.glyphs[day.sign]).font(.system(size: 34)).foregroundStyle(FreeInk.wine).frame(width: 52, height: 52)
                .background(Circle().fill(LinearGradient(colors: [FreeInk.rose.opacity(0.35), .white.opacity(0.7)], startPoint: .top, endPoint: .bottom)))
            VStack(alignment: .leading, spacing: 2) {
                Text(L("luck.sign.\(day.sign)")).font(FreeInk.font(19, .heavy)).foregroundStyle(FreeInk.title).lineLimit(1)
                Text(Self.today).font(FreeInk.font(14, .semibold)).foregroundStyle(FreeInk.text.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
    }
}
