import Foundation

/// Фоны за ёлкой по кругу (картинки Res/show/bg*). «Без фона» есть только на показе (ShowBack.none)
enum Backdrop {
    static let all = ["bg1", "bg2", "bg3", "bg4", "bg5"]
    static func path(_ id: String) -> String { "show/" + id }
}

/// Фон и снег одной ёлки строкой — для сервера «С друзьями» и ролика. 23.12 (владелец): у каждого свой выбор на экране,
/// а в итоговом ролике — фон и снег создателя ёлки. Чужие или незнакомые строки не ломают ролик: берётся то, что стоит по умолчанию
struct SceneLook: Codable, Equatable, Sendable {
    /// "bg1"…"bg5"
    var back: String
    /// "pink", "sparkle", "white" или "none"
    var snow: String

    /// мой выбор сейчас
    @MainActor static var mine: SceneLook { SceneLook(back: SceneBack.shared.id, snow: SnowChoice.shared.wire) }

    /// как прислал сервер, с проверкой: незнакомый фон — ретро-комната, незнакомый снег — розовый
    init(back: String, snow: String) {
        self.back = Backdrop.all.contains(back) ? back : Backdrop.all[0]
        self.snow = SnowKind.wire(snow)?.rawValue ?? SnowChoice.off
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(back: (try? c.decode(String.self, forKey: .back)) ?? "", snow: (try? c.decode(String.self, forKey: .snow)) ?? "")
    }

    /// фон и снег создателя с сервера «С друзьями» (FriendsLook): back — номер фона 1…5 в Backdrop.all, 0 — по умолчанию (ретро-комната)
    init(number: Int, snow: String) {
        self.init(back: number >= 1 && number <= Backdrop.all.count ? Backdrop.all[number - 1] : Backdrop.all[0], snow: snow)
    }

    /// номер фона для сервера: 1…5
    var number: Int { (Backdrop.all.firstIndex(of: back) ?? 0) + 1 }

    /// поменял фон или снег: если я создатель ёлки «С друзьями», сервер запомнит — итоговый ролик у всех будет с ними.
    /// Не создатель или вне ёлки — ничего не происходит (решает FriendsLookReport)
    @MainActor static func report() {
        let m = mine
        FriendsLookReport.report(back: m.number, snow: m.snow)
    }

    /// путь картинки фона для ролика и снимка (FriendsFilmPlan.back)
    var backPath: String? { Backdrop.path(back) }
    /// снег для ролика: nil — без снега
    var snowKind: SnowKind? { SnowKind.wire(snow) }
}

extension FriendsLook {
    /// фон и снег создателя для ролика и финала
    var scene: SceneLook { SceneLook(number: back, snow: snow) }
}
