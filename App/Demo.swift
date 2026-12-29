#if DEBUG
import Foundation
import UIKit

/// Только для автотеста со снимками экранов (в сборку App Store не попадает).
/// -demo: все ёлки уже наряжены (-bare: голые, -full: всего понемногу, все гирлянды и вся мишура); -retro, -pinksnow, -white, -candy: какая открыта; -near: ёлка-фото сразу крупно; -fresh: приложение как только что установленное
enum Demo {
    /// окно покупки в автотесте: -pay fresh | trial | ended | full, -price — цена, как в App Store, -quest 1 — ретро-квест пройден. Без -pay демо считается купленным
    static var shop: (stage: TrialClock.Stage, price: String?, quest: Bool)? {
        let a = ProcessInfo.processInfo.arguments, d = UserDefaults.standard
        guard a.contains("-demo") || a.contains("-fresh") else { return nil }
        let s: TrialClock.Stage = switch d.string(forKey: "pay") { case "trial": .trial(Date().addingTimeInterval(200_000)); case "ended": .ended; case "fresh": .fresh; default: .full }
        return (s, d.string(forKey: "price"), d.bool(forKey: "quest"))
    }

    /// р6: -old 1 — старый пользователь (установил до новой модели покупки): в одиночном у него квест и всё, как было
    static var old: Bool { UserDefaults.standard.bool(forKey: "old") }

    /// окно снизу сразу при запуске (для снимков): -sheet decor | buy | quest
    static var sheet: AppSheet? {
        guard let s = UserDefaults.standard.string(forKey: "sheet") else { return nil }
        return AppSheet(rawValue: s)
    }

    /// ёлка-фото сразу крупно, как после первого украшения
    static var near: Bool { ProcessInfo.processInfo.arguments.contains("-near") }

    static func prepare(_ catalog: Catalog) {
        let args = ProcessInfo.processInfo.arguments, d = UserDefaults.standard
        guard args.contains("-demo") || args.contains("-fresh") else { return }
        let store = DraftStore()
        store.wipe()
        if let id = Bundle.main.bundleIdentifier { d.removePersistentDomain(forName: id) }
        guard args.contains("-demo") else {
            let fm = FileManager.default
            if let u = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first { try? fm.removeItem(at: u.appendingPathComponent("gallery", isDirectory: true)) }
            return
        }
        for k in ["hint.toy", "hint.line", "hint.tree"] { d.set(true, forKey: k) }
        // -near: ёлка-фото на снимке крупно — готовый наряд не кладёт игрушки под ленту и за край (поле сверху — как у этих iPhone)
        let screen = UIScreen.main.bounds.size, top: CGFloat = screen.height <= 667 ? 20 : screen.height < 852 ? 47 : screen.height >= 956 ? 62 : 59
        let layout = DecorLayout(size: screen, top: top, trees: catalog.trees.map(\.shape))
        for t in catalog.trees {
            var h = EditHistory(SceneState(tree: t.id))
            let room = near ? layout.room(t.shape) : nil
            if !args.contains("-bare") { h.apply { $0 = args.contains("-full") ? Dressed.full(t, catalog) : Dressed.dressed(t, catalog, room: room) } }
            store.save(h, wait: true)
        }
        for id in ["retro", "pinksnow", "white", "candy"] where args.contains("-" + id) { d.set(id, forKey: "tree.last") }
    }
}
#endif
