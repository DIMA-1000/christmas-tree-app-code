import SwiftUI

/// Касания сцены: куда встаёт игрушка (мимо ленты, кнопок, нарисованных шаров), короткое касание, перелистывание ёлок и столбика
extension SceneTouch {
    /// вещь отпустили прямо на украшении «в руке»: там она закрыла бы его
    func onHand(_ id: UUID) -> Bool {
        guard model.strip.hangs, let i = model.state.items.first(where: { $0.id == id }) else { return false }
        return preview.insetBy(dx: -14, dy: -14).contains(CGPoint(x: CGFloat(i.x) * size.width, y: CGFloat(i.y) * size.height))
    }

    /// закрытая ёлка: этим движением на открытой взяли бы украшение или повели гирлянду; остальное листает столбик
    func decorates(_ p: CGPoint, _ flick: Bool) -> Bool {
        if model.strip.hangs { return preview.insetBy(dx: -8, dy: -8).contains(p) || HitTest.item(at: p, in: model.state.items, size: size) != nil }
        return !flick && !preview.contains(p) && model.catalog.shape(model.tree).contains(x: Double(p.x / size.width), y: Double(p.y / size.height))
    }

    /// у подставки: влево — следующая ёлка, вправо — предыдущая. Хватает короткого движения: полоса широкая, листает сразу
    func turnTree(_ v: DragGesture.Value) {
        let w = v.translation.width, fly = abs(w) > 24 ? v.predictedEndTranslation.width : w
        // палец в конце повернул обратно — не листаем
        guard w * fly > 0 else { return }
        switch Flick.turn(dx: Double(fly), dy: Double(v.translation.height), min: 22) {
        case .left: flow.turn(1)
        case .right: flow.turn(-1)
        default: break
        }
    }

    func swipe(_ v: DragGesture.Value) {
        // быстрый короткий бросок тоже листает: берём, куда палец летел
        let fly = v.predictedEndTranslation
        let dx = abs(v.translation.width) > 24 ? fly.width : v.translation.width, dy = abs(v.translation.height) > 24 ? fly.height : v.translation.height
        switch Flick.turn(dx: Double(dx), dy: Double(dy)) {
        case .up: model.swipeStrip(1)
        case .down: model.swipeStrip(-1)
        // вбок ёлку меняют только у подставки
        case .left, .right, nil: break
        }
    }

    /// коротко коснулись соседа, который попал в широкую зону вещи в пунктире, — пунктир переходит к нему
    func retap(_ p: CGPoint, _ id: UUID) {
        guard id == t.before, model.strip.hangs, let n = HitTest.item(at: p, in: model.state.items, size: size), n != id else { return }
        model.select(n)
    }

    /// короткое касание мимо висящих вещей
    func tap(_ p: CGPoint) {
        // было выделение — оно просто исчезает, вещь остаётся
        if t.before != nil { model.select(nil); return }
        if keys.contains(where: { $0.contains(p) }) { return }
        if model.strip.hangs {
            guard let e = model.focused, model.armed, flow.allow(e) else { pickLine(p); return }
            let shape = model.catalog.shape(model.tree)
            guard let aim = TreeFit.bottomTap(p, shape: shape, in: CGRect(origin: .zero, size: size)) else { Haptics.tap(); model.missed(); return }
            if e.isTop { model.place(e, x: 0, y: 0); return }
            let w = model.hungWidth(e), q = clear(aim, half: CGFloat(w) * size.width / 2)
            // Нижнее касание мягко садится на нижнюю ветку, остальное — точно под пальцем.
            // Под реальными кнопками не вешается; край игрушки может свешиваться с ветки.
            guard Self.exact(aim, q, half: CGFloat(w) * size.width / 2), open(q, w) else { Haptics.tap(); model.missed(); return }
            // нарисованный шар или бант ёлки-фото: рядом, на свободной ветке; места нет — не вешается
            guard !model.catalog.shape(model.tree).blocked(x: Double(q.x / size.width), y: Double(q.y / size.height), pad: TreeShape.toyPad * w) else {
                if let f = aside(q, w), open(f, w), model.mayHang(x: Double(f.x / size.width), y: Double(f.y / size.height), width: w) {
                    model.place(e, x: Double(f.x / size.width), y: Double(f.y / size.height))
                } else { Haptics.tap(); model.missed() }
                return
            }
            // занято (серое размытие): р7 (п.20) — мягко к ближайшему свободному месту рядом; нет такого — не вешается
            let qx = Double(q.x / size.width), qy = Double(q.y / size.height)
            if model.mayHang(x: qx, y: qy, width: w) { model.place(e, x: qx, y: qy); return }
            guard let f = model.freeNear(x: qx, y: qy, width: w, accept: { x, y in hangable(x, y, w) }) else { model.refuseTaken(); model.missed(); return }
            model.place(e, x: f.x, y: f.y)
        } else { pickLine(p) }
    }

    /// место после обхода ленты и кнопок — ещё под пальцем: сдвиг не больше трети ширины вещи
    static func exact(_ p: CGPoint, _ q: CGPoint, half: CGFloat) -> Bool { hypot(q.x - p.x, q.y - p.y) <= max(6, half * 2 / 3) }

    /// р6: игрушка шириной w (доля сцены) с серединой q (точки сцены) не под кнопками соседних ёлок и не под стеклом
    func open(_ q: CGPoint, _ w: Double) -> Bool {
        let half = CGFloat(w) * size.width / 2
        return reach(CGRect(x: q.x - half, y: q.y - half, width: half * 2, height: half * 2))
    }

    /// р7 (п.20): игрушка шириной w с серединой x, y (доли сцены) встанет здесь: на ветках, не на нарисованном шаре, не под кнопками и стеклом
    func hangable(_ x: Double, _ y: Double, _ w: Double) -> Bool {
        let s = model.catalog.shape(model.tree)
        return s.contains(x: x, y: y, margin: 0) && !s.blocked(x: x, y: y, pad: TreeShape.toyPad * w) && open(CGPoint(x: CGFloat(x) * size.width, y: CGFloat(y) * size.height), w)
    }

    /// вещь отпустили на занятом месте (серое размытие) или под кнопками соседних ёлок / стеклом: р7 (п.20) — рядом свободно, мягко встаёт туда;
    /// иначе новая возвращается в руку, висевшая — туда, где была. true — так и сделали
    func refuseDrop(_ i: DecorItem) -> Bool {
        guard !i.top, let now = model.state.items.first(where: { $0.id == i.id }) else { return false }
        let free = open(CGPoint(x: CGFloat(now.x) * size.width, y: CGFloat(now.y) * size.height), now.width)
        guard !free || !model.mayHang(x: now.x, y: now.y, width: now.width, except: i.id) else { return false }
        if free, let f = model.freeNear(x: now.x, y: now.y, width: now.width, except: i.id, accept: { x, y in hangable(x, y, now.width) }) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) { model.move(i.id) { $0.x = f.x; $0.y = f.y } }
            Haptics.land()
            return true
        }
        model.giveBack(i, fresh: t.half)
        // 24.12: новую половинку пары не приняли — она снова в руке (ничего не потрачено), промах считается для стрелки к паре
        if t.half != nil { model.missed() }
        // недоступно (под кнопками) — только вибрация; занято — и подсказка
        if free { model.refuseTaken() } else { Haptics.tap() }
        return true
    }

    private func pickLine(_ p: CGPoint) { model.select(HitTest.strand(at: p, in: model.state.strands, width: size.width, shape: model.catalog.shape(model.tree))) }

    /// место рядом с лентой и кнопками ёлок: сбоку — не заходит под карточки, сразу под ними — опускается ниже
    private func clear(_ p: CGPoint, half: CGFloat) -> CGPoint {
        // В нижних ярусах не сдвигаем открытую ветку из-за квадратной рамки игрушки:
        // reach проверяет точку касания по настоящим кнопкам, а не весь свисающий край.
        let shape = model.catalog.shape(model.tree)
        if TreeFit.bottomBranch(p, shape: shape, in: CGRect(origin: .zero, size: size)),
           reach(CGRect(x: p.x - half, y: p.y - half, width: half * 2, height: half * 2)) { return p }
        var q = CGPoint(x: min(p.x, rightLimit(p.y) - 8, side - half), y: p.y)
        while q.y < p.y + half, q.x > rightLimit(q.y - half) - 8 { q.y += 2 }
        // слева вверху кнопки (р8: два столбика): вещь остаётся правее них
        for z in keys + keys.prefix(1) where q.y - half < z.maxY && q.x < z.maxX + half {
            // сразу под кнопками ближе опустить, чем увести вбок
            if q.y >= z.maxY, z.maxX + half - q.x > z.maxY + half - q.y { q.y = z.maxY + half } else { q.x = z.maxX + half }
        }
        // Нижние боковые ветки больше не поднимаем искусственно до полосы свайпа.
        return q
    }

    /// ближайшее свободное место у нарисованного шара или банта (координаты сцены в точках): на ёлке и не под кнопками. nil — нет
    private func aside(_ q: CGPoint, _ w: Double) -> CGPoint? {
        let s = model.catalog.shape(model.tree), pad = TreeShape.toyPad * w
        guard let f = s.freed(x: Double(q.x / size.width), y: Double(q.y / size.height), pad: pad) else { return nil }
        let r = clear(CGPoint(x: CGFloat(f.x) * size.width, y: CGFloat(f.y) * size.height), half: CGFloat(w) * size.width / 2)
        let x = Double(r.x / size.width), y = Double(r.y / size.height)
        return s.contains(x: x, y: y, margin: 0) && !s.blocked(x: x, y: y, pad: pad * 0.9) ? r : nil
    }

    func carry(_ i: DecorItem, _ dx: Double, _ dy: Double) {
        if !flow.finger { flow.finger = true }
        model.begin()
        model.move(i.id) { n in
            let p = CGPoint(x: CGFloat(i.x + dx) * size.width, y: CGFloat(i.y) * size.height + CGFloat(dy))
            let s = model.catalog.shape(model.tree), pad = TreeShape.toyPad * i.width
            let aim = i.top ? p : (TreeFit.bottomTap(p, shape: s, in: CGRect(origin: .zero, size: size)) ?? p)
            var q = clear(aim, half: CGFloat(i.width) * size.width / 2)
            // по нарисованному шару или банту игрушка скользит краем, на него не встаёт
            if !i.top, s.blocked(x: Double(q.x / size.width), y: Double(q.y / size.height), pad: pad) {
                // рядом нет свободного места — игрушка остаётся, где была
                guard let f = s.freed(x: Double(q.x / size.width), y: Double(q.y / size.height), pad: pad) else { return }
                q = clear(CGPoint(x: CGFloat(f.x) * size.width, y: CGFloat(f.y) * size.height), half: CGFloat(i.width) * size.width / 2)
                // свободное место ушло под ленту или кнопки и снова легло на шар — тоже остаётся
                if s.blocked(x: Double(q.x / size.width), y: Double(q.y / size.height), pad: pad * 0.9) { return }
            }
            n.x = Double(q.x / size.width)
            n.y = Double(q.y / size.height)
        }
    }
}
