import Foundation

/// р10: из чего собран ролик. Меняется состав ёлки (поздно пришли вещи), снег, фон, участники или сроки — ролик другой.
/// «Готов» у участника (done) и прочее состояние сервера ролик не меняют — пересборки нет
struct FilmKey: Equatable {
    let tree: String
    let kind: String
    let snow: String
    let look: FriendsLook?
    let placements: [FriendsPlacement]
    let members: [Pair]
    let endsAt: Double?
    let finishedAt: Double?

    struct Pair: Equatable {
        let no: Int
        let emblem: String
    }

    init(_ s: FriendsState, snow: String) {
        tree = s.id
        kind = s.tree
        self.snow = snow
        look = s.look
        placements = s.placements
        members = s.members.map { Pair(no: $0.no, emblem: $0.emblem) }
        endsAt = s.endsAt
        finishedAt = s.finishedAt
    }
}
