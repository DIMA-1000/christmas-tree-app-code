import Foundation

/// Ролик «С друзьями»: сроки с сервера любые, вещей сколько угодно — план ролика не вылетает (аудит r7)
func friendsFilmChecks(_ check: (Bool, String) -> Void) {
    let odd: [Double?] = [nil, 0, -1, 1e300, -1e300, .infinity, -.infinity, .nan, 1_700_000_000_000]
    var sane = true
    for e in odd {
        for f in odd {
            let s = FriendsEpisodes.seconds(endsAt: e, finishedAt: f)
            if !(s.isFinite && s >= 1 && s <= FriendsEpisodes.playSeconds) { sane = false }
        }
    }
    check(sane, "ролик: время украшения из любых сроков сервера — от 1 с до 30 мин")

    var whole = true
    for n in [0, 1, 2, 110, 3300] {
        for sec in [1.0, 59, 61, 1800] {
            let p = FriendsEpisodes.make(count: n, seconds: sec, from: FriendsReel.intro + 0.4, to: FriendsReel.build)
            let covered = p.episodes.last?.upTo ?? 0
            // у каждой вещи своё время вылета, и оно не убывает: кадр берёт ep.starts[i] для каждой вещи списка
            if p.starts.count != n || covered != n || zip(p.starts, p.starts.dropFirst()).contains(where: { $0 > $1 }) { whole = false }
            let t = FriendsReel.shown(p.starts, at: FriendsReel.build)
            if t < 0 || t > n { whole = false }
        }
    }
    check(whole, "ролик: у каждой вещи (0–3300) есть время вылета, этапы покрывают все")

    check(FriendsEpisodes.seat(5, of: 0) == (0.5, 1.03) && FriendsEpisodes.seat(-1, of: 3) == (0.5, 1.03) && FriendsEpisodes.seat(3, of: 3) == (0.5, 1.03),
          "ролик: вещь без автора или чужой номер — место снизу, без выхода за список")
}

/// р8 (владелец 24.12, «Поделиться» ждала ~30 с): неподвижная основа кадра копируется строками памяти (FilmPlate), летящая линия — своим куском
func filmPlateChecks(_ check: (Bool, String) -> Void) {
    // копия холста: у буфера кадра строка длиннее — каждая строка на своё место, хвост строки не тронут
    let w = 5, h = 4, sb = w * 4, db = w * 4 + 12
    var src = [UInt8](repeating: 0, count: sb * h), dst = [UInt8](repeating: 0xAB, count: db * h)
    for i in src.indices { src[i] = UInt8(i % 251) }
    src.withUnsafeBytes { s in dst.withUnsafeMutableBytes { d in FilmPlate.copy(s.baseAddress!, rowBytes: sb, to: d.baseAddress!, rowBytes: db, width: w, rows: h) } }
    let rows = (0..<h).allSatisfy { y in Array(dst[y * db..<y * db + sb]) == Array(src[y * sb..<(y + 1) * sb]) && dst[y * db + sb..<(y + 1) * db].allSatisfy { $0 == 0xAB } }
    check(rows, "ролик: основа кадра копируется строками, хвост строки буфера не тронут")
    var same = [UInt8](repeating: 0, count: sb * h)
    src.withUnsafeBytes { s in same.withUnsafeMutableBytes { d in FilmPlate.copy(s.baseAddress!, rowBytes: sb, to: d.baseAddress!, rowBytes: sb, width: w, rows: h) } }
    check(same == src, "ролик: холсты одной строки — одна копия целиком")

    // непустой кусок прозрачного холста и его вырезка
    let W = 9, H = 7, rb = W * 4 + 8
    var clear = [UInt32](repeating: 0, count: rb / 4 * H)
    let empty = clear.withUnsafeBytes { FilmPlate.box($0.baseAddress!, rowBytes: rb, width: W, height: H) }
    check(empty == nil, "ролик: пустой холст — куска нет")
    clear[2 * rb / 4 + 3] = 0x8000_0000; clear[5 * rb / 4 + 6] = 1; clear[4 * rb / 4 + 1] = 0xFF00_0000
    // мусор за краем строки (буфер длиннее) не считается
    clear[3 * rb / 4 + W] = 0xFFFF_FFFF
    let b = clear.withUnsafeBytes { FilmPlate.box($0.baseAddress!, rowBytes: rb, width: W, height: H) }
    check(b.map { $0 == (1, 2, 6, 4) } ?? false, "ролик: кусок с лампочками или линией — ровно по непустым точкам \(String(describing: b))")
    if let b {
        var out = [UInt32](repeating: 7, count: b.w * b.h)
        clear.withUnsafeBytes { s in out.withUnsafeMutableBytes { d in FilmPlate.crop(s.baseAddress!, rowBytes: rb, x: b.x, y: b.y, w: b.w, h: b.h, to: d.baseAddress!, rowBytes: b.w * 4) } }
        var ok = true
        for y in 0..<b.h {
            for x in 0..<b.w {
                let at: Int = (b.y + y) * (rb / 4) + b.x + x
                if out[y * b.w + x] != clear[at] { ok = false }
            }
        }
        check(ok && out.filter { $0 != 0 }.count == 3, "ролик: вырезка куска — те же точки на тех же местах")
    }

    // готовая ёлка — основа кадра только когда она закрывает всё; переходы (тает, возвращается) — как раньше, наложением
    let step = 1.0 / Double(FriendsReel.fps)
    var base = true
    for f in 0..<FriendsReel.frames {
        let t = Double(f) * step, c = FilmPlate.cover(t)
        let want = t < FriendsReel.intro || c.fadeIn >= 1 || c.back >= 1
        if FilmPlate.fullBase(t) != want || c.fadeIn < 0 || c.fadeIn > 1 || c.back < 0 || c.back > 1 { base = false }
    }
    check(base && !FilmPlate.fullBase(FriendsReel.intro + 0.31) && !FilmPlate.fullBase(FriendsReel.build + 0.2) && FilmPlate.fullBase(FriendsReel.build + 0.36),
          "ролик: основа — готовая ёлка до сборки и когда она вернулась целиком; во время сборки — собранная")

    // картинки летящих линий: держатся только те, что ещё в полёте
    var sprites: [Int: Int] = [1: 1, 4: 4, 9: 9]
    FilmPlate.keep(&sprites, from: 4)
    check(sprites.keys.sorted() == [4, 9], "ролик: севшие линии забыты (память iPhone SE)")
}

/// р10: ролик финала пересобирается только когда поменялось то, что в нём видно
func filmKeyChecks(_ check: (Bool, String) -> Void) {
    let me = FriendsMember(no: 1, emblem: "star", done: false), pal = FriendsMember(no: 2, emblem: "moon", done: false)
    let toy = FriendsPlacement(uid: "a", kind: .toy, art: "b1", x: 0.5, y: 0.5, width: 0.1, angle: 0, cells: [3], seq: 1, no: 1)
    let s = FriendsState(id: "t1", code: "12356", tree: "modern", phase: .finished, now: 0, lobbyEnds: 0, endsAt: 10, finishedAt: 10, owner: true,
                         me: me, members: [me, pal], hand: [], placements: [toy], toys: "", lines: "", hung: 1, total: 2, rev: 5)
    let k = FilmKey(s, snow: "pink")
    var same = s
    same.rev = 6
    same.now = 99
    same.members[1].done = true
    check(FilmKey(same, snow: "pink") == k, "ролик: новое состояние сервера с тем же составом ёлки — тот же ролик, без пересборки")
    var late = s
    var toy2 = toy
    toy2.uid = "b"; toy2.no = 2; toy2.seq = 2
    late.placements.append(toy2)
    check(FilmKey(late, snow: "pink") != k, "ролик: поздно пришла вещь — ролик собирается заново")
    var moved = s
    moved.placements[0].x = 0.4
    check(FilmKey(moved, snow: "pink") != k, "ролик: та же вещь на другом месте (число то же) — ролик собирается заново")
    check(FilmKey(s, snow: "white") != k, "ролик: другой снег — другой ролик")
}
