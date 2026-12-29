import Foundation

/// 23.12 (владелец): 9 круглых кнопок под ёлкой. Справа 4 обычных (игрушки, парные, гирлянды, мишура), слева 4 ретро (то же) с замочком,
/// посередине внизу сердечки (все сердечки ретро и обычные) с замочком. Обычные — набор «modern», ретро — «retro», на любой ёлке
enum DecorGroup: String, CaseIterable, Identifiable, Sendable {
    case toy, pair, garland, tinsel
    case retroToy, retroPair, retroGarland, retroTinsel
    case heart

    var id: String { rawValue }
    static let regular: [DecorGroup] = [.toy, .pair, .garland, .tinsel]
    static let retro: [DecorGroup] = [.retroToy, .retroPair, .retroGarland, .retroTinsel]

    var kind: DecorKind {
        switch self {
        case .toy, .retroToy: .toy
        case .pair, .retroPair: .pair
        case .garland, .retroGarland: .garland
        case .tinsel, .retroTinsel: .tinsel
        case .heart: .heart
        }
    }

    var isRetro: Bool { Self.retro.contains(self) }
    /// набор украшений; у сердечек — общий столбик
    var set: String? { self == .heart ? nil : isRetro ? "retro" : "modern" }
    /// без разовой покупки или квеста закрыты ретро и сердечки
    var locked: Bool { isRetro || self == .heart }

    /// картинка кнопки — из самих украшений
    var art: String {
        switch self {
        case .toy: "modern/toys/toy_01"
        case .pair: "modern/key_pair"
        case .garland: "modern/garlands/gar_12"
        case .tinsel: "modern/tinsel/tin_03"
        case .retroToy: "retro/toys/toy_12"
        case .retroPair: "retro/key_pair"
        case .retroGarland: "retro/garlands/gar_04"
        case .retroTinsel: "retro/tinsel/tin_07"
        case .heart: "ui/key_heart"
        }
    }
    /// мишура — круглая картинка во весь круг; остальное — целиком внутри круга
    var fills: Bool { kind == .tinsel }

    static func of(kind: DecorKind, set: String) -> DecorGroup {
        if kind == .heart { return .heart }
        let retro = set == "retro"
        switch kind {
        case .toy: return retro ? .retroToy : .toy
        case .pair: return retro ? .retroPair : .pair
        case .garland: return retro ? .retroGarland : .garland
        case .tinsel: return retro ? .retroTinsel : .tinsel
        case .heart: return .heart
        }
    }
}
