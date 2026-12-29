import Foundation

/// Ответы сервера. Разбираются терпимо: чего-то нет или вид незнакомый — берётся запасное значение, а не ошибка
struct FriendsWire: Decodable {
    private var id: String?, code: String?, tree: String?, phase: String?
    private var now: Double?, lobbyEnds: Double?, endsAt: Double?, finishedAt: Double?
    private var owner: Bool?
    private var me: Member?
    private var members: [Soft<Member>]?
    private var hand: [Soft<Piece>]?
    private var placements: [Soft<Placement>]?
    private var toys: String?, lines: String?
    private var hung: Int?, total: Int?, rev: Int?
    private var free: Bool?, quota: Int?, left: Int?
    private var look: Look?
    private var paid: Bool?

    /// без номера, фазы и меня самого состояние ничего не значит
    var state: FriendsState? {
        guard let id, let phase = phase.flatMap(FriendsPhase.init(rawValue:)), let me = me?.plain else { return nil }
        let time = now ?? Date().timeIntervalSince1970 * 1000
        return FriendsState(id: id, code: code ?? "", tree: tree ?? "modern", phase: phase, now: time, lobbyEnds: lobbyEnds ?? time, endsAt: endsAt, finishedAt: finishedAt,
                            owner: owner ?? false, me: me, members: members?.compactMap { $0.value?.plain } ?? [me], hand: hand?.compactMap { $0.value?.plain } ?? [],
                            placements: placements?.compactMap { $0.value?.plain } ?? [], toys: toys ?? "", lines: lines ?? "", hung: hung ?? 0, total: total ?? 0, rev: rev ?? 0,
                            free: free, quota: quota.map { max(0, $0) }, left: left.map { max(0, $0) }, look: look?.plain, paid: paid)
    }

    private struct Look: Decodable {
        var back: Int?, snow: String?
        var plain: FriendsLook? { back.map { FriendsLook(back: max(0, $0), snow: snow ?? "pink") } }
    }

    /// {"state": …} из сокета; «pong» и всё остальное — nil
    static func pushed(_ data: Data) -> FriendsState? {
        struct Push: Decodable { var state: FriendsWire? }
        return (try? JSONDecoder().decode(Push.self, from: data))?.state?.state
    }

    private struct Member: Decodable {
        var no: Int?, emblem: String?, done: Bool?
        var plain: FriendsMember? { no.map { FriendsMember(no: $0, emblem: emblem ?? "lx_s01", done: done ?? false) } }
    }

    private struct Piece: Decodable {
        var uid: String?, kind: DecorKind?, art: String?, top: Bool?
        var plain: FriendsPiece? {
            guard let uid, let kind, let art else { return nil }
            return FriendsPiece(uid: uid, kind: kind, art: art, top: top ?? false)
        }
    }

    private struct Placement: Decodable {
        var uid: String?, kind: DecorKind?, art: String?, top: Bool?
        var x: Double?, y: Double?, width: Double?, angle: Double?
        var path: [Int]?, cells: [Int]?
        var seq: Int?, no: Int?
        var plain: FriendsPlacement? {
            guard let uid, let kind, let art else { return nil }
            return FriendsPlacement(uid: uid, kind: kind, art: art, top: top ?? false, x: x, y: y, width: width, angle: angle, path: path, cells: cells ?? [], seq: seq, no: no)
        }
    }

    /// одна испорченная запись не портит весь список
    private struct Soft<T: Decodable>: Decodable {
        let value: T?
        init(from d: Decoder) throws { value = try? T(from: d) }
    }
}

struct FriendsPeekWire: Decodable {
    var tree: String?, count: Int?
    var plain: FriendsPeek { FriendsPeek(tree: tree ?? "modern", count: count ?? 1) }
}

/// {"error":"<код>"}
struct FriendsRefusal: Decodable {
    var error: String?

    static func read(_ data: Data) -> FriendsError {
        switch (try? JSONDecoder().decode(Self.self, from: data))?.error {
        case "notfound": return .notFound
        case "full": return .full
        case "wait": return .wait
        case "taken": return .taken
        case "spent": return .spent
        case "paid": return .paid
        // чужая, стёртая или уже начатая ёлка
        case "closed", "gone", "member": return .closed
        default: return .server
        }
    }
}
