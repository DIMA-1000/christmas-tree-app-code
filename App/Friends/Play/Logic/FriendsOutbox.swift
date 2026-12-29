import Foundation

/// Повешенное, о котором сервер ещё не знает. Видно на ёлке сразу; нет связи — ждёт и уходит позже, ничего не теряется.
/// Лежит в настройках приложения: закрыли экран или приложение — после возврата досылается
struct FriendsOutbox: Codable, Equatable, Sendable {
    /// чья ёлка (FriendsState.id)
    var tree = ""
    var list: [FriendsPlacement] = []
    /// сервер ответил «принято», а его состояние ещё не пришло
    var sent: Set<String> = []

    var isEmpty: Bool { list.isEmpty }
    func has(_ uid: String) -> Bool { list.contains { $0.uid == uid } }

    /// следующее неотправленное
    var next: FriendsPlacement? { list.first { !sent.contains($0.uid) } }

    mutating func add(_ p: FriendsPlacement) {
        guard !has(p.uid) else { return }
        list.append(p)
    }

    mutating func remove(_ uid: String) {
        list.removeAll { $0.uid == uid }
        sent.remove(uid)
    }

    mutating func done(_ uid: String) { if has(uid) { sent.insert(uid) } }

    /// пришло состояние сервера: принятое уходит; другая ёлка или финал — всё непосаженное сгорает
    mutating func settle(_ s: FriendsState) {
        guard s.id == tree, s.phase == .decorating else { self = FriendsOutbox(tree: s.id); return }
        let there = Set(s.placements.map(\.uid)), mine = Set(s.hand.map(\.uid))
        // уже на ёлке; или принято, а его нет ни в руке, ни на ёлке — сервер о нём забыл, держать нечего
        list.removeAll { there.contains($0.uid) || (sent.contains($0.uid) && !mine.contains($0.uid)) }
        sent = sent.filter { has($0) }
    }

    /// мои украшения в полосе: что ещё не повешено
    func hand(_ s: FriendsState) -> [FriendsPiece] { s.hand.filter { !has($0.uid) } }
}
