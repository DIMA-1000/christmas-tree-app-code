import Foundation

/// Ёлка с друзьями: общий договор приложения и сервера (server/friends). Поля JSON совпадают с именами здесь.
/// Описание целиком — FRIENDS.md
enum FriendsRules {
    /// Standalone export: the live backend is opt-in. Set FRIENDS_BACKEND_HOST in the
    /// Xcode target/xcconfig to your own deployment's HTTPS hostname (or root HTTPS URL).
    /// Missing or unresolved settings never trigger a request to a real server.
    static let backendHost: String? = {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "FriendsBackendHost") as? String else { return nil }
        return parseBackendHost(value)
    }()

    /// Placeholder only for local invite formatting and DEBUG fixtures. FriendsNet will not connect to it.
    static let host = backendHost ?? "friends.example.invalid"

    /// Validate an opt-in HTTPS endpoint; no credentials, URL path, query, non-HTTPS scheme or custom port.
    static func parseBackendHost(_ value: String) -> String? {
        let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, !raw.contains("$(") else { return nil }
        let url = raw.contains("://") ? raw : "https://\(raw)"
        guard let u = URLComponents(string: url), u.scheme?.lowercased() == "https",
              let name = u.host?.lowercased(), !name.isEmpty, name.contains("."),
              name.range(of: "^[a-z0-9.-]+$", options: .regularExpression) != nil,
              !name.hasSuffix(".invalid"), u.user == nil, u.password == nil,
              u.port == nil || u.port == 443, u.query == nil, u.fragment == nil,
              u.path.isEmpty || u.path == "/" else { return nil }
        let labels = name.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.allSatisfy({ !$0.isEmpty && $0.count <= 63 && $0.first != "-" && $0.last != "-" }),
              name.count <= 253 else { return nil }
        return name
    }
    static let most = 30
    static let codeLength = 5
    /// сетка занятых мест на сцене 3:5
    static let gridW = 48, gridH = 80
}

enum FriendsPhase: String, Codable, Sendable { case lobby, decorating, finished }

/// Участник: номер и значок (украшение из общего столбика «сердце», lx_…). Имён и фото нет
struct FriendsMember: Codable, Equatable, Identifiable, Sendable {
    var no: Int
    var emblem: String
    /// всё своё повесил
    var done: Bool
    var id: Int { no }
}

/// Украшение, которое досталось мне
struct FriendsPiece: Codable, Equatable, Identifiable, Sendable {
    var uid: String
    /// toy, garland, tinsel или heart
    var kind: DecorKind
    var art: String
    /// верхушка: одна на ёлку
    var top: Bool
    /// 23.12: выбрано свободно (не выдано сервером) — сервер спишет один кусок из выданного
    var free: Bool? = nil
    var id: String { uid }
}

/// Повешенное украшение. Координаты — как у DecorItem и Strand (сцена 3:5)
struct FriendsPlacement: Codable, Equatable, Identifiable, Sendable {
    var uid: String
    var kind: DecorKind
    var art: String
    var top: Bool = false
    /// игрушка
    var x: Double?
    var y: Double?
    var width: Double?
    var angle: Double?
    /// гирлянда или мишура
    var path: [Int]?
    /// клетки сетки, которые занимает украшение (row * gridW + column)
    var cells: [Int]
    /// ставит сервер
    var seq: Int?
    var no: Int?
    /// 23.12: свободный выбор (сервер спишет один кусок из выданного)
    var free: Bool? = nil
    var id: String { uid }
}

/// Фон и снег создателя: их видят все в итоговом ролике. back — номер фона (кнопка-подарок, 0 — обычный), snow — pink, shiny, white, none
struct FriendsLook: Codable, Equatable, Sendable {
    var back: Int
    var snow: String
}

struct FriendsState: Codable, Equatable, Sendable {
    var id: String
    /// 5 цифр без четвёрки; после старта вход закрыт
    var code: String
    /// какая ёлка: modern, retro, white, candy
    var tree: String
    var phase: FriendsPhase
    /// миллисекунды от 1970: часы сервера и сроки
    var now: Double
    var lobbyEnds: Double
    var endsAt: Double?
    var finishedAt: Double?
    var owner: Bool
    var me: FriendsMember
    var members: [FriendsMember]
    /// что мне досталось и ещё не повешено
    var hand: [FriendsPiece]
    /// пока украшают — только мои и верхушка (чужое — маски toys/lines, серым); после финала — все, по порядку seq. Сервер сборки 54 (2b0bffc) слал всё — приложение рисует только своё
    var placements: [FriendsPlacement]
    /// занятые клетки всех участников, base64 битовой маски (младший бит первым): игрушки и линии отдельно
    var toys: String
    var lines: String
    /// р10: занятые клетки только чужих вещей (без верхушки), пока украшают — ровно то, что сервер не пускает (серое). nil — сервер до р10
    var otherToys: String? = nil
    var otherLines: String? = nil
    /// сколько всего украшений повешено и роздано
    var hung: Int
    var total: Int
    var rev: Int
    /// 23.12 (сервер после выкладки): можно вешать любое украшение — списывается один из выданных
    var free: Bool? = nil
    /// сколько украшений выдано мне и сколько ещё осталось (счётчик «9/10»)
    var quota: Int? = nil
    var left: Int? = nil
    /// фон и снег создателя для ролика
    var look: FriendsLook? = nil
    /// р6: сервер признал мою разовую покупку в этой ёлке (ретро вешает только купивший). nil — старый сервер
    var paid: Bool? = nil
}

/// Ответ на ввод кода: какая ёлка и сколько в ней друзей
struct FriendsPeek: Codable, Equatable, Sendable {
    var tree: String
    var count: Int
}

enum FriendsError: Error, Equatable, Sendable {
    case offline
    /// такого кода нет или вход на ёлку уже закрыт (её начали украшать или она закончилась)
    case notFound
    case full
    /// слишком много неверных кодов: подождать минуту
    case wait
    /// место уже заняли
    case taken
    /// 23.12: выданные мне украшения кончились (409 spent) — повтор бесполезен
    case spent
    /// р6: ретро или особая ёлка без подтверждённой покупки (403 paid)
    case paid
    case closed
    case server
}
