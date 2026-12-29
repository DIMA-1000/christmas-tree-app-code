import SwiftUI

/// Язык приложения: при запуске — язык телефона; выбранный в шестерёнке действует сразу и только до закрытия приложения
final class Lang: ObservableObject {
    static let shared = Lang()
    @Published private(set) var current: Language
    fileprivate let texts: LangTexts

    private init() {
        let l = Language.device(Locale.preferredLanguages)
        current = l
        texts = LangTexts(Self.load(l))
    }

    func choose(_ l: Language) {
        guard l != current else { return }
        // сначала тексты, потом язык: экраны перерисуются уже с новыми
        texts.use(Self.load(l))
        current = l
    }

    static let english = Bundle.main.path(forResource: "en", ofType: "lproj").flatMap { Bundle(path: $0) } ?? .main

    private static func load(_ l: Language) -> Bundle {
        for name in [l.table, "en"] {
            if let p = Bundle.main.path(forResource: name, ofType: "lproj"), let b = Bundle(path: p) { return b }
        }
        return .main
    }
}

/// Уже найденные тексты выбранного языка. Надпись спрашивают много раз за кадр, а ищется она в файле один раз;
/// сменили язык — всё найденное забывается. Текстов около 130, поэтому предел не нужен
private final class LangTexts: @unchecked Sendable {
    private let lock = NSLock()
    private var bundle: Bundle
    private var known: [String: String] = [:]

    init(_ b: Bundle) { bundle = b }

    func use(_ b: Bundle) {
        lock.lock(); defer { lock.unlock() }
        bundle = b
        known = [:]
    }

    func text(_ key: String) -> String {
        lock.lock(); defer { lock.unlock() }
        if let t = known[key] { return t }
        let s = bundle.localizedString(forKey: key, value: nil, table: nil)
        let t = s == key ? Lang.english.localizedString(forKey: key, value: nil, table: nil) : s
        known[key] = t
        return t
    }
}

/// Тексты: Localizable.xcstrings, все надписи есть на 34 языках. Если какой-то не хватит — показывается английская
func L(_ key: String) -> String { Lang.shared.texts.text(key) }
