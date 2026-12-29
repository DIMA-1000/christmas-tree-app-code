import UIKit

/// Собирает гирлянду и мишуру из готового кусочка: полоска режется на узкие ломтики, ломтики ложатся вдоль линии пальца,
/// целые лампочки висят на проводе ровно. Одна и та же отрисовка на экране и в снимке.
/// Координаты — точки сцены шириной width, начало слева вверху.
/// pixels — ширина сцены в точках устройства: под неё разбираются картинки; nil — снимок, полный размер без запаса в памяти
enum StrandArt {

    /// rot — поворот ломтиков к линии, tall — во сколько раз они выше, shift — с какого ломтика начать: так мишура пышнее и колючая по краям
    private static func lay(_ tape: Tape, _ walk: LineWalk, unit: CGFloat, width: CGFloat, axis: CGFloat, taper: Bool,
                            rot: CGFloat = 0, tall: CGFloat = 1, shift: Int = 0, in x: CGContext) {
        // unit — ширин сцены в точке листа
        let step = Double(tape.step * unit)
        guard step > 0, width > 0, !tape.slices.isEmpty else { return }
        let n = max(1, Int((walk.length / step).rounded())), k = walk.length / Double(n) / step
        let w = tape.sliceWidth * unit * width * CGFloat(max(1, k)), h = tape.height * unit * width * tall
        for i in 0..<n {
            let s = walk.length * (Double(i) + 0.5) / Double(n)
            let at = walk.at(s)
            let t = taper ? CGFloat(StrandSpec.taper(s, length: walk.length, thick: Double(tape.height * unit))) : 1
            x.saveGState()
            x.translateBy(x: CGFloat(at.p.x) * width, y: CGFloat(at.p.y) * width)
            x.rotate(by: CGFloat(at.angle) + rot)
            x.scaleBy(x: 1, y: -1)
            x.draw(tape.slices[(i + shift) % tape.slices.count], in: CGRect(x: -w / 2, y: -h * t * (1 - axis), width: w, height: h * t))
            x.restoreGState()
        }
    }

    /// р8 (владелец 24.12): передние веточки ёлки — лист веточек, вырезанных из картинки ёлки чётким плотным контуром
    /// (Res/trees/<id>_front, tools/branch_map.py), и где каждая лежит на сцене (TwigPick)
    struct Cover {
        let sheet: CGImage
        /// во сколько раз лист уменьшен при разборе
        let factor: CGFloat
        let twigs: [TwigPick.Twig]
        let width: CGFloat

        /// размер разбора листа: под ширину сцены в точках устройства pixels — как сама ёлка на экране (TreeWarm берёт тот же)
        static func side(_ shape: TreeShape, pixels: CGFloat) -> Int? {
            guard let s = shape.branches?.sheet, s.count == 4, s[2] > 0, pixels > 0 else { return nil }
            return ArtStore.step(CGFloat(max(s[0], s[1])) * CGFloat(shape.picture.w) * pixels / CGFloat(s[2]))
        }

        /// веточки ёлки tree для сцены шириной width; pixels — ширина сцены в точках устройства (nil — снимок, в памяти не остаётся)
        static func of(_ tree: String, shape: TreeShape, width: CGFloat, pixels: CGFloat?) -> Cover? {
            let twigs = TwigPick.twigs(shape)
            guard width > 0, !twigs.isEmpty, let s = shape.branches?.sheet, s.count == 4, s[0] > 0,
                  let side = side(shape, pixels: pixels ?? width),
                  let cg = ArtStore.shared.decode(ArtPath.front(tree), side: side, keep: pixels != nil)?.cgImage else { return nil }
            return Cover(sheet: cg, factor: CGFloat(cg.width) / CGFloat(s[0]), twigs: twigs, width: width)
        }

        /// веточки поверх того, что уже нарисовано в слое, и только на нём: те, что пересекают линию walk полутолщины half (ширины сцены).
        /// Каждая — целиком своей формой, плотная: мишура в этом месте будто вырезана по контуру веточки
        fileprivate func draw(over walk: LineWalk, half: Double, in x: CGContext) {
            let picked = TwigPick.pick(walk, half: half, twigs: twigs)
            guard !picked.isEmpty else { return }
            x.saveGState(); defer { x.restoreGState() }
            x.setBlendMode(.sourceAtop)
            for k in picked {
                let t = twigs[k], f = factor
                let px0 = (CGFloat(t.sx) * f).rounded(.down), py0 = (CGFloat(t.sy) * f).rounded(.down)
                let px1 = (CGFloat(t.sx + t.sw) * f).rounded(.up), py1 = (CGFloat(t.sy + t.sh) * f).rounded(.up)
                guard px1 > px0, py1 > py0, let piece = sheet.cropping(to: CGRect(x: px0, y: py0, width: px1 - px0, height: py1 - py0)) else { continue }
                // кусочек листа → его место на сцене: точка листа = рамка веточки / её размер в листе
                let kx = CGFloat(t.x1 - t.x0) * width / CGFloat(t.sw), ky = CGFloat(t.y1 - t.y0) * width / CGFloat(t.sh)
                let r = CGRect(x: CGFloat(t.x0) * width + (px0 / f - CGFloat(t.sx)) * kx, y: CGFloat(t.y0) * width + (py0 / f - CGFloat(t.sy)) * ky,
                               width: (px1 - px0) / f * kx, height: (py1 - py0) / f * ky)
                x.saveGState()
                x.translateBy(x: r.minX, y: r.maxY)
                x.scaleBy(x: 1, y: -1)
                x.draw(piece, in: CGRect(origin: .zero, size: r.size))
                x.restoreGState()
            }
        }
    }

    /// Мишура (владелец 24.12): сплошная, плотная и насыщенная, как сама фольга на картинке — ничего полупрозрачного,
    /// без осветления, цветных отливов и белых звёздочек-искр; блеск — только свой, из картинки фольги. Без тени и серых пятен.
    /// Под пальцем (live) — без веточек поверх: они появляются, когда линия легла.
    /// cover — передние веточки ёлки: местами настоящая веточка пересекает мишуру чётким контуром (заходит с края), не вуалью
    static func tinsel(_ walk: LineWalk, _ e: Catalog.Entry, set: String, width: CGFloat, pixels: CGFloat? = nil, live: Bool = false, cover: Cover? = nil, in x: CGContext) {
        let unit = CGFloat(StrandSpec.tinselScale)
        guard let t = e.tile, t.count == 2, walk.points.count > 1, walk.length > 0,
              let tape = TapeStore.tape(ArtPath.tile(e.id, set: set), width: CGFloat(t[0]), step: StrandSpec.tinselSlice, zoom: pixels.map { $0 * unit }, solid: true) else { return }
        x.saveGState(); defer { x.restoreGState() }
        x.interpolationQuality = .high
        x.setBlendMode(.normal)
        x.setAlpha(1)
        // свой слой: веточки ложатся только на эту мишуру
        x.beginTransparencyLayer(in: StrandBox.frame(walk.points, StrandBox.reach(e), width: width, grid: 1), auxiliaryInfo: nil)
        // пышность: те же ломтики чуть наискось и выше — по краям торчат колючие пряди той же плотной фольги
        for f in StrandSpec.fluff { lay(tape, walk, unit: unit, width: width, axis: 0.5, taper: true, rot: CGFloat(f.rot), tall: CGFloat(StrandSpec.fluffTall), shift: f.shift, in: x) }
        lay(tape, walk, unit: unit, width: width, axis: 0.5, taper: true, in: x)
        if !live, let cover { cover.draw(over: walk, half: Double(tape.height * unit) * StrandSpec.tinselHalf, in: x) }
        x.endTransparencyLayer()
    }

    /// что рисовать у гирлянды
    enum Layer: Equatable {
        /// провод и лампочки как на картинке
        case plain
        /// провод и лампочки, которые мягко светятся: гирлянда под пальцем, пока её ведут
        case glow
        /// провод и погасшие лампочки, затемнённые на столько
        case dark(Double)
        /// только горящие лампочки со свечением: чётные или нечётные; nil — все
        case lit(Int?)
    }

    /// cover — р8: передние веточки ёлки местами пересекают провод чётким контуром; лампочки всегда на виду
    static func garland(_ walk: LineWalk, _ e: Catalog.Entry, set: String, width: CGFloat, layer: Layer, pixels: CGFloat? = nil, cover: Cover? = nil, in x: CGContext) {
        guard let l = e.light, l.bulbs.count == 3, l.wire.count == 2, l.step > 0, walk.length > 0, width > 0 else { return }
        x.saveGState(); defer { x.restoreGState() }
        x.interpolationQuality = .high
        let unit = CGFloat(StrandSpec.bulbSize / l.step)
        let bright: Bool
        let group: Int?
        if case .lit(let g) = layer { bright = true; group = g } else { bright = false; group = nil }
        var shade = 0.0
        if case .dark(let d) = layer { shade = d }
        if !bright, let wire = TapeStore.tape(ArtPath.wire(e.id, set: set), width: CGFloat(l.wire[0]), step: StrandSpec.wireSlice, zoom: pixels.map { $0 * unit }) {
            // провод под веточками только у повешенной: свой слой, чтобы хвоя легла лишь на него
            let over = layer == .glow ? nil : cover
            if over != nil { x.beginTransparencyLayer(in: StrandBox.frame(walk.points, StrandBox.reach(e), width: width, grid: 1), auxiliaryInfo: nil) }
            lay(wire, walk, unit: unit, width: width, axis: CGFloat(l.wireY), taper: false, in: x)
            if let over {
                over.draw(over: walk, half: Double(wire.height * unit) * 0.5, in: x)
                x.endTransparencyLayer()
            }
        }
        // три картинки лампочек и их свет — по разу на линию
        let pics = l.bulbs.enumerated().map { i, b in
            ArtStore.shared.decode(ArtPath.bulb(e.id, i, set: set), side: pixels.map { ArtStore.step(CGFloat(max(b.w, b.h)) * unit * $0) } ?? 256, keep: pixels != nil)?.cgImage
        }
        let halos = bright ? l.bulbs.map { Halo($0.c) } : []
        let spots = layer == .glow ? l.bulbs.map { GlowSpot.image($0.c) } : []
        let n = StrandSpec.bulbs(walk.length)
        for i in 0..<n where group == nil || i % 2 == group {
            guard let cg = pics[i % 3] else { continue }
            let b = l.bulbs[i % 3], at = walk.at(StrandSpec.position(i, count: n, length: walk.length))
            let w = CGFloat(b.w) * unit * width, h = CGFloat(b.h) * unit * width
            x.saveGState()
            x.translateBy(x: CGFloat(at.p.x) * width, y: CGFloat(at.p.y) * width)
            x.rotate(by: CGFloat(StrandSpec.tilt(at.angle)))
            x.scaleBy(x: 1, y: -1)
            let box = CGRect(x: -w * CGFloat(b.ax), y: -h * (1 - CGFloat(b.ay)), width: w, height: h)
            // р8: красная, синяя, малиновая погасшая — темнее, чтобы мигание было видно
            if layer == .glow { soft(cg, spots[i % 3], box, in: x) } else { bulb(cg, box, dark: BulbTone.shade(b.c, shade), halo: bright ? halos[i % 3] : nil, in: x) }
            x.restoreGState()
        }
    }

    /// спокойный свет: готовое пятно под лампочкой и чуть света поверх неё
    private static func soft(_ cg: CGImage, _ spot: CGImage?, _ box: CGRect, in x: CGContext) {
        let side = max(box.width, box.height)
        func light(_ r: CGFloat, _ power: CGFloat) {
            guard let spot else { return }
            x.setAlpha(power)
            x.draw(spot, in: CGRect(x: box.midX - r, y: box.midY - r, width: r * 2, height: r * 2))
            x.setAlpha(1)
        }
        light(side * CGFloat(StrandSpec.halo), 0.8)
        x.draw(cg, in: box)
        x.setBlendMode(.plusLighter)
        light(side * 0.55, 0.65)
        x.setBlendMode(.normal)
    }

    private static func bulb(_ cg: CGImage, _ box: CGRect, dark: Double, halo: Halo?, in x: CGContext) {
        if let halo {
            let c = CGPoint(x: box.midX, y: box.midY), side = max(box.width, box.height)
            halo.wide(c, radius: side * CGFloat(StrandSpec.halo), in: x)
            x.draw(cg, in: box)
            x.setBlendMode(.plusLighter)
            halo.core(c, radius: side * 0.55, in: x)
        } else if dark > 0 {
            // погасшая: та же картинка, затемнённая по своей форме
            x.beginTransparencyLayer(in: box.insetBy(dx: -1, dy: -1), auxiliaryInfo: nil)
            x.draw(cg, in: box)
            x.setBlendMode(.sourceAtop)
            x.setFillColor(UIColor.black.withAlphaComponent(CGFloat(dark)).cgColor)
            x.fill(box)
            x.endTransparencyLayer()
        } else {
            x.draw(cg, in: box)
        }
    }
}
