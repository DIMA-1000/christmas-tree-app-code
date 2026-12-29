import Foundation

/// Окна снизу: матовое стекло iPhone, полоска сверху; закрываются свайпом вниз, свайпом вправо и касанием мимо
enum AppSheet: String, Identifiable {
    case settings
    /// 22.12 (владелец): коснулись закрытого украшения (4-го и дальше любого вида) — «откроются после квеста для друзей», ниже разовая покупка
    case decor
    /// разовая покупка всего приложения: с особой ёлки и из шестерёнки
    case buy
    /// ретро-квест: отправить ёлку друзьям (Япония и Корея — 4 места с LINE или KakaoTalk, остальные — 3) — открыть все украшения, кисти и фоны
    case quest
    /// одно окно на все виды: смена вида (украшение → квест → «‹», шестерёнка → покупка) меняет содержимое в той же шторке,
    /// без закрытия и повторного выезда; высота подстраивается (SheetBody)
    var id: String { "app" }
}

enum AppInfo {
    /// Настройки отдельного приложения. Пустой / неразрешённый build setting отключает ссылку.
    private static func configured(_ name: String) -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: name) as? String else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty || value.contains("$(") ? nil : value
    }
    private static func httpsURL(_ name: String) -> URL? {
        guard let raw = configured(name), let parts = URLComponents(string: raw),
              parts.scheme?.lowercased() == "https", let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil else { return nil }
        return parts.url
    }
    static var support: String {
        guard let email = configured("SupportEmail"), email.contains("@") else { return "" }
        return email
    }
    static var store: URL? { httpsURL("AppStoreURL") }
    static var terms: URL? { httpsURL("TermsURL") }
    /// Политика на языке приложения, если задана своя страница.
    static var privacy: URL? {
        guard let base = httpsURL("PrivacyBaseURL"), var parts = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }
        let t = Lang.shared.current.table
        parts.fragment = ["ja", "ko", "ru"].contains(t) ? t : "en"
        return parts.url
    }
    static var version: String { (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0" }
}
