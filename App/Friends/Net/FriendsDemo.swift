#if DEBUG
import Foundation

/// Только для автотеста со снимками экранов: ёлка с друзьями без сервера. -room — комната (я создатель, 12 человек), -play — украшаем, -done — финал
enum FriendsDemo {
    static let state: FriendsState? = {
        let a = ProcessInfo.processInfo.arguments
        guard a.contains("-demo") || a.contains("-fresh") else { return nil }
        let phase: FriendsPhase? = a.contains("-room") ? .lobby : a.contains("-play") ? .decorating : a.contains("-done") ? .finished : nil
        guard let phase else { return nil }
        let now = Date().timeIntervalSince1970 * 1000, min = 60_000.0
        let members = (1...12).map { FriendsMember(no: $0, emblem: String(format: "lx_s%02d", $0), done: phase == .finished) }
        let hand = phase == .decorating ? [
            FriendsPiece(uid: "d1", kind: .toy, art: "toy_02", top: false), FriendsPiece(uid: "d2", kind: .toy, art: "toy_05", top: false),
            FriendsPiece(uid: "d3", kind: .garland, art: "gar_03", top: false), FriendsPiece(uid: "d4", kind: .tinsel, art: "tin_02", top: false),
            FriendsPiece(uid: "d5", kind: .heart, art: "lx_s04", top: false),
        ] : []
        return FriendsState(id: "demo", code: "58213", tree: "modern", phase: phase, now: now, lobbyEnds: now + 9 * min + 41_000,
                            endsAt: phase == .lobby ? nil : now + 24 * min, finishedAt: phase == .finished ? now : nil, owner: true,
                            me: members[0], members: members, hand: hand, placements: phase == .finished ? dressed : [], toys: "", lines: "", hung: phase == .finished ? 110 : 37, total: 110, rev: 1,
                            // 23.12: свободный выбор — панель 9 кнопок и 7 плиток, счётчик «9/10»
                            free: phase == .decorating ? true : nil, quota: phase == .decorating ? 10 : nil, left: phase == .decorating ? 9 : nil)
    }()

    /// финал: наряженная зелёная ёлка, украшения поровну от всех двенадцати
    private static var dressed: [FriendsPlacement] {
        let c = Catalog.load(ArtStore.shared.catalogURL)
        guard let t = c.trees.first(where: { $0.id == "modern" }) else { return [] }
        let s = Dressed.dressed(t, c)
        let lines = s.strands.enumerated().map { n, l in
            FriendsPlacement(uid: "l\(n)", kind: l.kind, art: l.art, path: l.path, cells: [], no: n % 12 + 1)
        }
        let toys = s.items.enumerated().map { n, i in
            FriendsPlacement(uid: "t\(n)", kind: .toy, art: i.art, top: i.top, x: i.x, y: i.y, width: i.width, angle: i.angle, cells: [], no: n % 12 + 1)
        }
        return lines + toys
    }
}
#endif
