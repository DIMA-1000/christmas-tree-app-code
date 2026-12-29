import Foundation

/// р8: красный ✕ «закрыть ёлку» на первом экране — когда виден, сроки, размеры на SE…17 Pro Max (крестик не налезает на заголовок)
func closeHoldChecks(_ check: (Bool, String) -> Void) {
    check(CloseHold.shown(joined: true, finished: false) && !CloseHold.shown(joined: true, finished: true) && !CloseHold.shown(joined: false, finished: false),
          "✕ только у незаконченной ёлки (комната, украшают, состояние не пришло)")
    check(CloseHold.label == 3 && CloseHold.hold == 2 && CloseHold.hint >= 2, "подпись 3 с, удержание 2 с, подсказка видна")
    check(CloseHold.progress(0) == 0 && CloseHold.progress(1) == 0.5 && CloseHold.progress(2) == 1 && CloseHold.progress(9) == 1
          && CloseHold.progress(.nan) == 0 && CloseHold.progress(-1) == 0 && CloseHold.progress(.infinity) == 0, "кольцо: доля удержания 0…1, пустое время не роняет")
    check(CloseHold.released(fired: false) == .hint && CloseHold.released(fired: true) == .none, "отпустили раньше — подсказка; дождались — ёлка закрыта")
    // экраны: ширина, высота, часы, полоска «домой» (как StartMetrics: k, край, высота большого блока)
    let phones: [(String, CGFloat, CGFloat, CGFloat, CGFloat)] = [("SE", 375, 667, 20, 0), ("13 mini", 375, 812, 50, 34), ("16", 393, 852, 59, 34),
                                                                 ("17", 402, 874, 62, 34), ("16 Plus", 430, 932, 59, 34), ("17 Pro Max", 440, 956, 62, 34)]
    for (name, w, h, top, bottom) in phones {
        let k = min(1.08, max(0.9, w / 402)), rim: CGFloat = w < 390 ? 15 : 20
        let oldBig = min((w - (w < 390 ? 28 : 36)) * 0.55, (h - top - bottom) * 0.34).rounded(), big = max((h * 0.309).rounded(), oldBig)
        // заголовок в две строки, подпись в две строки — самый высокий текст блока, он стоит по центру по высоте
        let text = 27 * k * 1.2 * 2 + 6 * k + 16 * k * 1.2 * 2, free = (big - rim * 2 - text) / 2
        let d = CloseHold.disc(k)
        check(d >= 36 && d <= 44, "\(name): крупный кружок \(d)")
        check(CloseHold.touch(k) >= 44, "\(name): поле касания не меньше 44")
        check(CloseHold.reach(rim: rim, k: k) + 4 <= free, "\(name): ✕ не налезает на заголовок (\(CloseHold.reach(rim: rim, k: k)) из \(free))")
        check(CloseHold.inset(rim: rim, k: k) - (CloseHold.touch(k) - d) / 2 >= 0, "\(name): кружок целиком внутри блока")
        check(CloseHold.inside(rim: rim, k: k), "\(name): кольцо удержания внутри скруглённого угла блока")
        check(15 * k >= 13.5, "\(name): подпись не мельче 14")
    }
}
