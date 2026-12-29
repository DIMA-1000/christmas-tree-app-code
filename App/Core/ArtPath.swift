import Foundation

/// Пути картинок без расширения (находится webp, png или jpg)
enum ArtPath {
    static func tree(_ id: String) -> String { "trees/\(id)" }
    /// ёлка-фото: мягкое продление краёв фото
    static func back(_ id: String) -> String { "trees/\(id)_back" }
    /// р8: передние веточки ёлки — поверх мишуры и провода (tools/branch_map.py)
    static func front(_ id: String) -> String { "trees/\(id)_front" }
    static func item(_ kind: DecorKind, _ id: String, set: String) -> String { let (id, set) = own(id, set); return kind == .heart ? "common/\(id)" : "\(set)/\(folder(kind))/\(id)" }
    static func wire(_ id: String, set: String) -> String { let (id, set) = own(id, set); return "\(set)/garlands/\(id)_wire" }
    static func bulb(_ id: String, _ n: Int, set: String) -> String { let (id, set) = own(id, set); return "\(set)/garlands/\(id)_\(n % 3 + 1)" }
    static func tile(_ id: String, set: String) -> String { let (id, set) = own(id, set); return "\(set)/tinsel/\(id)_tile" }

    /// 23.12 (владелец): обычные и ретро-украшения — на любой ёлке. Украшение не из набора ёлки помечено своим набором: «toy_12@retro».
    /// Без пометки — набор ёлки (старые сохранения и «С друзьями» не меняются)
    static let mark: Character = "@"
    /// чужой набор украшения; nil — набор ёлки
    static func foreign(_ id: String) -> String? { id.firstIndex(of: mark).map { String(id[id.index(after: $0)...]) } }
    /// номер картинки без пометки и её набор
    static func own(_ id: String, _ set: String) -> (String, String) {
        guard let i = id.firstIndex(of: mark) else { return (id, set) }
        return (String(id[..<i]), String(id[id.index(after: i)...]))
    }
    /// пометить украшение набором
    static func marked(_ id: String, _ set: String) -> String { "\(id)\(mark)\(set)" }
    /// висящее украшение
    static func hanging(_ art: String, set: String) -> String { item(.of(art: art), art, set: set) }
    static func folder(_ kind: DecorKind) -> String {
        switch kind {
        case .toy: return "toys"
        case .garland: return "garlands"
        case .tinsel: return "tinsel"
        case .pair: return "pairs"
        case .heart: return "common"
        }
    }
}
