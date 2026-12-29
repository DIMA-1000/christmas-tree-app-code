import Foundation

/// 39 языков App Store. table — чьи тексты показываются (английский Австралии и Великобритании — один и тот же)
struct Language: Equatable, Identifiable, Sendable {
    let id: String
    let flag: String
    let name: String
    var table: String
    var rightToLeft: Bool { table == "ar" || table == "he" }

    private init(_ id: String, _ flag: String, _ name: String, _ table: String? = nil) { self.id = id; self.flag = flag; self.name = name; self.table = table ?? id }

    static let all: [Language] = [
        .init("ja", "🇯🇵", "日本語"), .init("ko", "🇰🇷", "한국어"),
        .init("en-US", "🇺🇸", "English (US)", "en"), .init("en-GB", "🇬🇧", "English (UK)", "en"),
        .init("en-AU", "🇦🇺", "English (Australia)", "en"), .init("en-CA", "🇨🇦", "English (Canada)", "en"),
        .init("ar", "🇸🇦", "العربية"), .init("ca", "🇦🇩", "Català"), .init("cs", "🇨🇿", "Čeština"), .init("da", "🇩🇰", "Dansk"),
        .init("de", "🇩🇪", "Deutsch"), .init("el", "🇬🇷", "Ελληνικά"), .init("es", "🇪🇸", "Español"), .init("es-MX", "🇲🇽", "Español (México)", "es"),
        .init("fi", "🇫🇮", "Suomi"), .init("fr", "🇫🇷", "Français"), .init("fr-CA", "🇨🇦", "Français (Canada)", "fr"), .init("he", "🇮🇱", "עברית"),
        .init("hi", "🇮🇳", "हिन्दी"), .init("hr", "🇭🇷", "Hrvatski"), .init("hu", "🇭🇺", "Magyar"), .init("id", "🇮🇩", "Bahasa Indonesia"),
        .init("it", "🇮🇹", "Italiano"), .init("ms", "🇲🇾", "Bahasa Melayu"), .init("nl", "🇳🇱", "Nederlands"), .init("nb", "🇳🇴", "Norsk"),
        .init("pl", "🇵🇱", "Polski"), .init("pt-BR", "🇧🇷", "Português (Brasil)"), .init("pt-PT", "🇵🇹", "Português (Portugal)"), .init("ro", "🇷🇴", "Română"),
        .init("ru", "🇷🇺", "Русский"), .init("sk", "🇸🇰", "Slovenčina"), .init("sv", "🇸🇪", "Svenska"), .init("th", "🇹🇭", "ไทย"),
        .init("tr", "🇹🇷", "Türkçe"), .init("uk", "🇺🇦", "Українська"), .init("vi", "🇻🇳", "Tiếng Việt"),
        .init("zh-Hans", "🇨🇳", "简体中文"), .init("zh-Hant", "🇹🇼", "繁體中文"),
    ]

    /// язык телефона (список предпочтений iPhone) → язык приложения; незнакомый — английский
    static func device(_ preferred: [String]) -> Language {
        for p in preferred {
            let full = p.replacingOccurrences(of: "_", with: "-")
            if let l = all.first(where: { $0.id.lowercased() == full.lowercased() }) { return l }
            let part = full.split(separator: "-").map(String.init)
            guard let base = part.first?.lowercased() else { continue }
            if base == "zh" { return find(part.contains { ["hant", "tw", "hk", "mo"].contains($0.lowercased()) } ? "zh-Hant" : "zh-Hans") }
            if base == "pt" { return find(part.count > 1 && part.last?.uppercased() != "BR" ? "pt-PT" : "pt-BR") }
            if base == "no" || base == "nn" { return find("nb") }
            if base == "iw" { return find("he") }
            if base == "in" { return find("id") }
            if base == "en" { return find("en-US") }
            if base == "es" { return find(part.count > 1 && part.last?.uppercased() != "ES" ? "es-MX" : "es") }
            if let l = all.first(where: { $0.id == base }) { return l }
        }
        return find("en-US")
    }

    static func find(_ id: String) -> Language { all.first { $0.id == id } ?? all[2] }
}
