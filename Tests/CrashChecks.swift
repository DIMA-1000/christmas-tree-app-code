import Foundation

/// Вылеты сборки 50 (аудит r7, п.1–4): то, что можно проверить без iPhone.
/// root — папка slots/ChristmasTree (рядом с Res/catalog.json)
func crashChecks(root: URL, _ check: (Bool, String) -> Void) {
    // п.1–4: замена #selector на Selector("x") попала из проверки типов в сам код — CADisplayLink звал несуществующий метод «x»:
    // приложение падало, как только ехала лента справа (прокрутка столбика) или качались игрушки от наклона телефона
    let app = root.appendingPathComponent("App")
    var bad: [String] = []
    if let files = FileManager.default.enumerator(atPath: app.path) {
        for case let f as String in files where f.hasSuffix(".swift") {
            if let s = try? String(contentsOf: app.appendingPathComponent(f), encoding: .utf8), s.contains("Selector(\"x\")") { bad.append(f) }
        }
    }
    check(bad.isEmpty, "вылет: Selector(\"x\") в коде \(bad)")
    for f in ["Strip/LoopMotion.swift", "Scene/Tilt.swift"] {
        let s = (try? String(contentsOf: app.appendingPathComponent(f), encoding: .utf8)) ?? ""
        check(s.contains("@objc func tick(_ l: CADisplayLink)") && s.contains("selector: #selector(Ticker.tick(_:))"), "вылет: кадры \(f) зовут свой tick")
    }

    // п.1: лента по кругу — любые номера, и вверх (отрицательные), и пустая
    check(LoopMath.wrap(-1, 7) == 6 && LoopMath.wrap(-15, 7) == 6 && LoopMath.wrap(7, 7) == 0 && LoopMath.wrap(5, 0) == 0 && LoopMath.wrap(Int.min / 2, 7) >= 0, "лента: номер по кругу вверх и вниз")
    for p in [-1000.5, -3.2, -0.4, 0, 2.7, 999.9] {
        let w = LoopMath.window(pos: p, visible: 9)
        check(w.lowerBound <= w.upperBound && w.count == 12, "лента: окно карточек при \(p)")
    }

    // п.4: повтор финала режет список по шагам — шаги растут и не выходят за список при любом числе украшений
    for n in [0, 1, 2, 7, 33, 110, 131] {
        for every in [0.12, 0.2] {
            let st = FriendsReel.steps(FriendsReel.times(n, from: 0.6, to: 12), every: every)
            let ups = st.map(\.upTo)
            check(zip(ups, ups.dropFirst()).allSatisfy { $0 < $1 } && (ups.last ?? 0) == n && ups.allSatisfy { $0 >= 1 && $0 <= n }, "финал: шаги повтора \(n)")
            // список стал короче, пока шёл повтор: срез min(count, max(from, upTo)) не выходит за край
            let shorter = max(0, n - 5)
            var from = 0, ok = true
            for s in st { let up = min(shorter, max(from, s.upTo)); ok = ok && from <= up && up <= shorter; from = up }
            check(ok, "финал: короткий список во время повтора \(n)")
        }
    }

    // занятые места: любые размеры — без вылета (пусто или клетки сетки)
    var m = FriendsMask()
    m.insert(FriendsCells.toy(x: 0.5, y: 0.5, width: 0.1))
    for size in [0, -1, .nan, .infinity, 1e-9, 0.05, 0.6, 1e9] {
        let z = Taken.zone(m, size: size, hangs: true), l = Taken.zone(m, size: size, hangs: false)
        check(z.bytes.count == FriendsMask().bytes.count && l.bytes.count == z.bytes.count, "занятые места: размер \(size)")
    }
    check(FriendsCells.toy(x: .nan, y: 0.5, width: 0.1).isEmpty && FriendsCells.toy(x: 0.5, y: 0.5, width: .infinity).isEmpty && FriendsCells.toy(x: -5, y: 9, width: 0.1).isEmpty, "клетки игрушки: пустое и за краем")
}
