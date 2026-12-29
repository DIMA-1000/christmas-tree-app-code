import Foundation
import Combine

/// Какой снег идёт вокруг ёлки. Снежинки — картинки владельца (Res/snow/w*, p*), вырезанные из его листов
enum SnowKind: String, CaseIterable, Sendable {
    /// розовый: розовые кристаллы разного размера — идёт с самого начала
    case pink
    /// блестящий: мелкие кристаллы и много мерцающих искорок. Строка "shiny" — как у сервера «С друзьями»
    case sparkle = "shiny"
    /// белый светящийся: серебряные кристаллы, размытые для глубины и мерцающие точки
    case white
    /// синий светящийся — снежинки «Живых обоев» (их снег glow): голубые кристаллы и светящиеся точки. Старые сборки «С друзьями»
    /// строку "blue" не знают и показывают розовый (SnowKind.wire)
    case blue

    /// подпись для VoiceOver
    var label: String {
        switch self {
        case .pink: "snow.pink"
        case .sparkle: "snow.sparkle"
        case .white: "snow.white"
        case .blue: "snow.blue"
        }
    }

    /// выбор из строки (UserDefaults, сервер «С друзьями»): "none" и чужое — без снега / по умолчанию
    static func wire(_ s: String?) -> SnowKind? {
        guard let s else { return .pink }
        return s == SnowChoice.off ? nil : (SnowKind(rawValue: s) ?? .pink)
    }
}

/// Выбор снега: одна из пяти кнопок (розовый, блестящий, белый, синий, без снега). Помнится между запусками, сначала — розовый
final class SnowChoice: ObservableObject {
    static let shared = SnowChoice()
    private static let key = "snow.kind"
    /// «без снега» в строке
    static let off = "none"

    @Published private(set) var kind: SnowKind?

    private init() { kind = SnowKind.wire(UserDefaults.standard.string(forKey: Self.key)) }

    /// строка для сервера и ролика
    var wire: String { kind?.rawValue ?? Self.off }

    func choose(_ k: SnowKind?) {
        guard k != kind else { return }
        kind = k
        UserDefaults.standard.set(k?.rawValue ?? Self.off, forKey: Self.key)
    }

    /// «Удалить все данные»: снова розовый снег, как при первом запуске
    func reset() {
        kind = .pink
        UserDefaults.standard.removeObject(forKey: Self.key)
    }
}

/// Снег идёт всегда; только при критическом перегреве телефона его нет (выбор при этом помнится).
/// Энергосбережение или нагрев снег не уменьшают (владелец 24.12: снега всегда много)
enum SnowPower {
    static var allowed: Bool {
        ProcessInfo.processInfo.thermalState != .critical
    }
    static var lite: Bool {
        let p = ProcessInfo.processInfo
        return p.isLowPowerModeEnabled || p.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
    }
}
