import Foundation

/// р8 (владелец 24.12: «Поделиться» и «Сохранить» ждали ролик ~30 с): то, что в ролике стоит на месте, лежит готовыми пикселями
/// и копируется в кадр строками памяти (memcpy), а не рисуется заново. Здесь только счёт и копирование байтов — без картинок
enum FilmPlate {
    /// чем закрыт кадр в момент t (t ≥ intro): fadeIn — готовая ёлка в начале тает, back — в конце возвращается.
    /// Готовая ёлка непрозрачна: если хоть одна из них целиком (≥ 1), всё, что под ней, не видно — основа кадра сразу она
    static func cover(_ t: Double) -> (fadeIn: Double, back: Double) {
        let fadeIn = min(1, max(0, (FriendsReel.intro + 0.3 - t) / 0.3)), back = min(1, max(0, (t - FriendsReel.build) / 0.35))
        return (fadeIn, back)
    }

    /// основа кадра — готовая ёлка (а не ёлка, собранная к моменту t): до начала сборки и когда готовая ёлка закрывает всё
    static func fullBase(_ t: Double) -> Bool {
        if t < FriendsReel.intro { return true }
        let c = cover(t)
        return c.fadeIn >= 1 || c.back >= 1
    }

    /// строки одного холста — в другой (холсты одного формата, 4 байта на точку; у буфера кадра строка бывает длиннее)
    static func copy(_ src: UnsafeRawPointer, rowBytes sb: Int, to dst: UnsafeMutableRawPointer, rowBytes db: Int, width: Int, rows: Int) {
        let line = width * 4
        guard line > 0, rows > 0, sb >= line, db >= line else { return }
        if sb == db { memcpy(dst, src, sb * (rows - 1) + line); return }
        for y in 0..<rows { memcpy(dst + y * db, src + y * sb, line) }
    }

    /// где на прозрачном холсте есть хоть одна непустая точка (премультиплицированный BGRA: пустая точка — все 4 байта 0).
    /// Ответ — x, y (строка сверху), ширина, высота; пусто — nil
    static func box(_ p: UnsafeRawPointer, rowBytes: Int, width: Int, height: Int) -> (x: Int, y: Int, w: Int, h: Int)? {
        guard width > 0, height > 0, rowBytes >= width * 4 else { return nil }
        var top = -1, bottom = -1, left = width, right = -1
        for y in 0..<height {
            let row = (p + y * rowBytes).assumingMemoryBound(to: UInt32.self)
            // строка пустая — дальше; иначе крайние непустые точки слева и справа (внутри уже найденного — не смотрим)
            var first = -1
            for x in 0..<width where row[x] != 0 { first = x; break }
            if first < 0 { continue }
            if top < 0 { top = y }
            bottom = y
            left = min(left, first)
            var last = width - 1
            while last > right, row[last] == 0 { last -= 1 }
            right = max(right, last)
        }
        guard top >= 0, right >= left else { return nil }
        return (left, top, right - left + 1, bottom - top + 1)
    }

    /// кусок холста (x, y, w, h) — в отдельный плотный холст той же точки
    static func crop(_ src: UnsafeRawPointer, rowBytes sb: Int, x: Int, y: Int, w: Int, h: Int, to dst: UnsafeMutableRawPointer, rowBytes db: Int) {
        copy(src + y * sb + x * 4, rowBytes: sb, to: dst, rowBytes: db, width: w, rows: h)
    }

    /// летящие линии (гирлянда, мишура) готовыми картинками: держать только те, что сейчас в полёте или садятся (с номера lo)
    static func keep<T>(_ sprites: inout [Int: T], from lo: Int) {
        guard sprites.keys.contains(where: { $0 < lo }) else { return }
        sprites = sprites.filter { $0.key >= lo }
    }
}
