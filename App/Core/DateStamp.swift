import Foundation

/// Ретро-дата на фото (бесплатное приложение, функции панели даты Тихой камеры): сегодня · дата и время · своя дата, шесть цветов, выключатель
struct DateStamp: Codable, Equatable, Sendable {
    enum Mode: String, Codable, Sendable { case date, dateTime, custom }

    var on = true
    var mode: Mode = .date
    /// своя дата: год (две цифры), месяц, день
    var custom: [Int]?
    /// номер цвета: 0 оранжевый, 1 красный, 2 розовый, 3 жёлтый, 4 зелёный, 5 белый
    var color = 0

    static let colors = 6

    /// «'26 12 19» или «'26 12 19  18:31»
    func text(now: Date, calendar: Calendar = DateStamp.calendar) -> String {
        if mode == .custom, let c = custom, c.count == 3 { return Self.day(c[0], c[1], c[2]) }
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let d = Self.day((c.year ?? 2026) % 100, c.month ?? 1, c.day ?? 1)
        return mode == .dateTime ? d + "  " + String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) : d
    }

    private static func day(_ y: Int, _ m: Int, _ d: Int) -> String { String(format: "'%02d %02d %02d", y, m, d) }

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }

    /// шесть цифр ГГММДД → своя дата; такой даты нет — nil
    static func parse(_ digits: String) -> [Int]? {
        let d = digits.compactMap(\.wholeNumberValue)
        guard d.count == 6 else { return nil }
        let y = d[0] * 10 + d[1], m = d[2] * 10 + d[3], day = d[4] * 10 + d[5]
        guard (1...12).contains(m), day >= 1 else { return nil }
        let c = Calendar(identifier: .gregorian)
        guard let date = c.date(from: DateComponents(year: 2000 + y, month: m, day: day)), c.component(.day, from: date) == day else { return nil }
        return [y, m, day]
    }
}

/// Семисегментные цифры: места на готовой картинке Тихой камеры (Res/date/digits)
enum DateGlyphs {
    static let cells: [(CGFloat, CGFloat)] = [(71, 205), (315, 383), (458, 593), (658, 782), (842, 970),
                                             (1035, 1156), (1220, 1350), (1432, 1544), (1602, 1738), (1805, 1935), (2018, 2075)]
    static let top: CGFloat = 264
    static let bottom: CGFloat = 455

    static func cell(_ ch: Character) -> (CGFloat, CGFloat)? {
        if ch == "'" { return cells[10] }
        guard let v = ch.wholeNumberValue, (0...9).contains(v) else { return nil }
        return cells[v]
    }

    static func advance(_ ch: Character, h: CGFloat) -> CGFloat {
        switch ch {
        case " ": return h * 0.45
        case ":": return h * 0.32
        case "-": return h * 0.5
        default: return cell(ch).map { ($0.1 - $0.0) * h / (bottom - top) + h * 0.08 } ?? 0
        }
    }

    static func width(_ s: String, h: CGFloat) -> CGFloat { s.reduce(0) { $0 + advance($1, h: h) } }
}
