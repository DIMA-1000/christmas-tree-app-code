import UIKit

/// Ролик «С друзьями»: то, что движется в кадре, — полёт украшений, значки друзей, подписи этапов, огни и салют
extension FriendsFilmScene {
    /// вещи в полёте и только что севшие: след, сама вещь, значок друга, искра на месте
    func flights(_ t: Double, in x: CGContext) {
        let fly = FriendsEpisodes.fly, life = FriendsEpisodes.linger
        let lo = FriendsReel.shown(ep.starts, at: t - fly - life), hi = FriendsReel.shown(ep.starts, at: t)
        // картинки линий, что уже сели, не нужны
        FilmPlate.keep(&sprites, from: lo)
        guard lo < hi else { return }
        let lift = Double(Self.height) * 0.08
        for i in lo..<hi {
            let p = plan.list[i], k = (t - ep.starts[i]) / fly, seat = owners[i], ink = colors[seat]
            let a = (x: Double(seats[seat].x), y: Double(seats[seat].y)), b = (x: Double(spots[i].x), y: Double(spots[i].y))
            // значок друга держится со стороны его места
            let dx = a.x - b.x, dy = a.y - b.y, len = max(1, (dx * dx + dy * dy).squareRoot()), u = CGPoint(x: dx / len, y: dy / len)
            let item = FriendsScene.item(p), side = item.map { CGFloat($0.width) * r.width * Lift.scale } ?? 60
            if k < 1 {
                let e = FriendsEpisodes.ease(k), at = FriendsEpisodes.arc(a, b, lift: lift, at: e), c = CGPoint(x: at.x, y: at.y)
                trail(a, b, k: k, lift: lift, ink: ink, in: x)
                let scale = CGFloat(0.45 + 0.55 * e), alpha = CGFloat(min(1, k / 0.12))
                if let item {
                    toy(item, at: c, scale: scale, spin: CGFloat((1 - e) * 0.9) * (a.x < b.x ? -1 : 1), alpha: alpha, in: x)
                } else {
                    line(i, at: c, from: spots[i], scale: scale, alpha: alpha, in: x)
                }
                author(p, at: CGPoint(x: c.x + u.x * (side * scale / 2 + 34), y: c.y + u.y * (side * scale / 2 + 34)), alpha: alpha, ink: ink, in: x)
            } else {
                let age = t - ep.starts[i] - fly
                spark(spots[i], age: age, ink: ink, in: x)
                author(p, at: CGPoint(x: spots[i].x + u.x * (side / 2 + 34), y: spots[i].y + u.y * (side / 2 + 34)),
                       alpha: CGFloat(max(0, 1 - age / life)), ink: ink, in: x)
            }
        }
    }

    /// три тающие точки позади летящей вещи — цвет друга
    private func trail(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), k: Double, lift: Double, ink: UIColor, in x: CGContext) {
        for j in 1...3 {
            let kj = k - 0.07 * Double(j)
            guard kj > 0 else { break }
            let p = FriendsEpisodes.arc(a, b, lift: lift, at: FriendsEpisodes.ease(kj)), d = CGFloat(11 - 2 * j)
            x.setFillColor(ink.withAlphaComponent(CGFloat(0.6 - 0.15 * Double(j)) * CGFloat(min(1, k / 0.2))).cgColor)
            x.fillEllipse(in: CGRect(x: p.x - d, y: p.y - d, width: d * 2, height: d * 2))
        }
    }

    private func toy(_ i: DecorItem, at c: CGPoint, scale: CGFloat, spin: CGFloat, alpha: CGFloat, in x: CGContext) {
        guard let img = toy(i) else { return }
        let side = CGFloat(i.width) * r.width * Lift.scale * scale
        x.saveGState()
        x.setAlpha(alpha)
        x.translateBy(x: c.x, y: c.y)
        x.rotate(by: CGFloat(i.angle) + spin)
        img.draw(in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        x.restoreGState()
    }

    /// гирлянда или мишура летит целиком, уменьшенная, и раскрывается на своём месте.
    /// р8: линия нарисована один раз за полёт (sprite), в кадре — только её картинка: раньше каждый кадр заново и через слой во весь кадр
    private func line(_ i: Int, at c: CGPoint, from mid: CGPoint, scale: CGFloat, alpha: CGFloat, in x: CGContext) {
        guard let s = sprite(i), let img = s.image else { return }
        x.saveGState()
        x.translateBy(x: c.x, y: c.y)
        x.scaleBy(x: scale, y: scale)
        x.translateBy(x: -mid.x, y: -mid.y)
        img.draw(in: s.at, blendMode: .normal, alpha: alpha)
        x.restoreGState()
    }

    /// линия вещи i на прозрачном холсте кадра на своём месте — непустым куском; один раз на полёт
    private func sprite(_ i: Int) -> FilmSprite? {
        if let s = sprites[i] { return s }
        if scratch == nil { scratch = Self.bitmap() }
        guard let c = scratch else { return nil }
        Self.wipe(c)
        Self.with(c) { Self.inScene(r, c) { draw(plan.list[i], in: c) } }
        let cut = Self.trim(c), s = FilmSprite(image: cut?.0, at: cut?.1 ?? .zero)
        sprites[i] = s
        return s
    }

    /// мягкая вспышка цвета друга там, где вещь села
    private func spark(_ c: CGPoint, age: Double, ink: UIColor, in x: CGContext) {
        let span = 0.35
        guard age < span else { return }
        let k = age / span, rad = CGFloat(24 + 56 * k), a = CGFloat(0.55 * (1 - k))
        let cs = [ink.withAlphaComponent(a).cgColor, ink.withAlphaComponent(0).cgColor]
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cs as CFArray, locations: [0, 1]) else { return }
        x.saveGState()
        x.setBlendMode(.plusLighter)
        x.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: rad, options: [])
        x.restoreGState()
    }

    /// значок друга: тёмный кружок, тонкое кольцо его цвета, его украшение
    private func author(_ p: FriendsPlacement, at c: CGPoint, alpha: CGFloat, ink: UIColor, in x: CGContext) {
        guard alpha > 0.01, let no = p.no, let id = plan.emblems[no], let img = badge(id) else { return }
        coin(img, at: c, d: 60, alpha: alpha, ink: ink, in: x)
    }

    private func coin(_ img: UIImage, at c: CGPoint, d: CGFloat, alpha: CGFloat, ink: UIColor, in x: CGContext) {
        let box = CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
        x.saveGState()
        x.setAlpha(alpha)
        x.setFillColor(ink.withAlphaComponent(0.9).cgColor)
        x.fillEllipse(in: box.insetBy(dx: -9, dy: -9))
        x.setFillColor(UIColor(white: 0.06, alpha: 0.82).cgColor)
        x.fillEllipse(in: box.insetBy(dx: -6, dy: -6))
        img.draw(in: box)
        x.restoreGState()
    }

    /// друзья у краёв кадра: кто сейчас бросил вещь — ярче и чуть крупнее
    func friends(_ t: Double, alpha: Double, in x: CGContext) {
        guard !plan.seats.isEmpty else { return }
        var pulse = [Double](repeating: 0, count: seats.count)
        let lo = FriendsReel.shown(ep.starts, at: t - 0.6), hi = FriendsReel.shown(ep.starts, at: t)
        if lo < hi { for i in lo..<hi { pulse[owners[i]] = max(pulse[owners[i]], sin(.pi * min(1, (t - ep.starts[i]) / 0.6))) } }
        for (n, no) in plan.seats.enumerated() {
            guard let id = plan.emblems[no], let img = badge(id) else { continue }
            let k = pulse[n], d = CGFloat(52 * (1 + 0.18 * k))
            coin(img, at: seats[n], d: d, alpha: CGFloat(alpha * (0.6 + 0.4 * k)), ink: colors[n], in: x)
        }
    }

    /// подпись этапа слева вверху и тонкая полоска: сколько уже повешено
    func stage(_ t: Double, in x: CGContext) {
        let at = CGPoint(x: 64, y: 60)
        var img: UIImage?, a = 0.0
        if t >= FriendsReel.build {
            img = done; a = min(1, (t - FriendsReel.build) / 0.25)
        } else {
            for (j, e) in ep.episodes.enumerated() {
                let v = FriendsEpisodes.labelAlpha(t, start: j == 0 ? FriendsReel.intro : e.start, end: e.end)
                if v > 0 { img = labels[j]; a = v; break }
            }
        }
        guard let img, a > 0 else { return }
        img.draw(in: CGRect(origin: at, size: img.size), blendMode: .normal, alpha: CGFloat(a))
        guard !plan.list.isEmpty else { return }
        let bar = CGRect(x: at.x + 4, y: at.y + img.size.height + 6, width: 150, height: 4)
        let part = CGFloat(baked) / CGFloat(plan.list.count)
        x.saveGState()
        x.setFillColor(UIColor(white: 1, alpha: 0.22 * CGFloat(a)).cgColor)
        UIBezierPath(roundedRect: bar, cornerRadius: 2).fill()
        x.setFillColor(UIColor(white: 1, alpha: 0.9 * CGFloat(a)).cgColor)
        if part > 0 { UIBezierPath(roundedRect: CGRect(x: bar.minX, y: bar.minY, width: bar.width * part, height: bar.height), cornerRadius: 2).fill() }
        x.restoreGState()
    }

    func draw(_ p: FriendsPlacement, in x: CGContext) {
        let w = r.width
        if let i = FriendsScene.item(p) {
            guard let img = toy(i) else { return }
            let side = CGFloat(i.width) * w * Lift.scale
            x.saveGState()
            x.translateBy(x: CGFloat(i.x) * w, y: CGFloat(i.y) * w / CGFloat(TreeShape.sceneAspect))
            x.rotate(by: CGFloat(i.angle))
            img.draw(in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
            x.restoreGState()
        } else if let l = FriendsScene.strand(p), let e = plan.catalog.entry(l.kind, l.art, tree: plan.tree) {
            // р8: волнами по веткам и местами под передними веточками — как на экране
            // pixels: w — полоски и лампочки под размер кадра и из памяти: летящая линия рисуется каждый кадр, без разбора картинок заново
            let shape = plan.catalog.shape(plan.tree), over = cover(shape)
            for walk in StrandForm.walks(l.path, kind: l.kind, shape: shape) {
                if l.kind == .tinsel { StrandArt.tinsel(walk, e, set: set, width: w, pixels: w, cover: over, in: x) } else {
                    StrandArt.garland(walk, e, set: set, width: w, layer: .plain, pixels: w, cover: over, in: x)
                    StrandArt.garland(walk, e, set: set, width: w, layer: .lit(nil), pixels: w, in: x)
                }
            }
        }
    }

    /// передние веточки ёлки ролика: разбираются один раз на весь ролик
    private func cover(_ shape: TreeShape) -> StrandArt.Cover? {
        if let c = covers { return c.first }
        let c = StrandArt.Cover.of(plan.tree, shape: shape, width: r.width, pixels: nil)
        covers = [c].compactMap { $0 }
        return c
    }

    private func toy(_ i: DecorItem) -> UIImage? {
        if let img = toys[i.art] { return img }
        let px = min(512, ArtStore.step(CGFloat(i.width) * r.width * Lift.scale))
        let img = ArtStore.shared.lifted(ArtPath.hanging(i.art, set: set), side: px, keep: false)
        toys[i.art] = img
        return img
    }

    private func badge(_ id: String) -> UIImage? {
        if let img = badges[id] { return img }
        let img = ArtStore.shared.decode(ArtPath.item(.heart, id, set: ""), side: 128, keep: false)
        badges[id] = img
        return img
    }

    /// лампочки ярче и мерцают (р8: только кусок с лампочками — вне его они прозрачные и ничего не добавляют)
    func glow(_ t: Double, strength: Double, in x: CGContext) {
        guard let lights else { return }
        let a = strength * (0.75 + 0.25 * sin(t * 4.2))
        lights.draw(in: lit, blendMode: .plusLighter, alpha: CGFloat(max(0, a)))
    }

    /// круглые искры без лучей: ядро и мягкий ореол
    func salute(_ t: Double, in x: CGContext) {
        let W = CGFloat(Self.width), H = CGFloat(Self.height), aspect = Double(W / H)
        x.saveGState()
        x.setBlendMode(.plusLighter)
        for b in bursts {
            let c = Self.color(b.color)
            for s in FriendsSalute.sparks(b, at: t, aspect: aspect) where s.alpha > 0.01 {
                let p = CGPoint(x: CGFloat(s.x) * W, y: CGFloat(s.y) * H), d = CGFloat(s.size) * W
                x.setFillColor(c.withAlphaComponent(CGFloat(s.alpha * 0.22)).cgColor)
                x.fillEllipse(in: CGRect(x: p.x - d * 1.3, y: p.y - d * 1.3, width: d * 2.6, height: d * 2.6))
                x.setFillColor(c.withAlphaComponent(CGFloat(s.alpha)).cgColor)
                x.fillEllipse(in: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d))
            }
        }
        x.restoreGState()
    }
}
