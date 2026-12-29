import SwiftUI

/// Все гирлянды и мишура: мишура под гирляндами. У каждой линии свой маленький холст: добавили или подвинули одну — остальные не перерисовываются
struct StrandsView: View, Equatable {
    let strands: [Strand]
    let catalog: Catalog
    let tree: String
    let width: CGFloat
    let lit: Bool
    /// линию ещё ведёт палец: холст растёт крупными шагами, а не с каждой точкой
    var live = true

    static func == (a: StrandsView, b: StrandsView) -> Bool {
        a.tree == b.tree && a.width == b.width && a.lit == b.lit && a.live == b.live && a.strands == b.strands
    }

    var body: some View {
        let lights = strands.filter { $0.kind == .garland }
        ZStack(alignment: .topLeading) {
            if width > 0 {
                pieces(strands.filter { $0.kind == .tinsel })
                if lit { StrandGlow(strands: lights, catalog: catalog, tree: tree, width: width) } else { pieces(lights) }
            }
        }
        .frame(width: width, height: width / CGFloat(TreeShape.sceneAspect), alignment: .topLeading)
        .clipShape(SceneBleed())
        .allowsHitTesting(false)
    }

    private func pieces(_ list: [Strand]) -> some View {
        let shape = catalog.shape(tree)
        return ForEach(list) { s in
            if let e = catalog.entry(s.kind, s.art, tree: tree) {
                StrandPiece(strand: s, entry: e, set: catalog.tree(tree).set, tree: tree, shape: shape, width: width, live: live).equatable().transition(.identity)
            }
        }
        // линия появляется и встаёт на место сразу, без наплыва
        .transaction(value: list) { $0.animation = nil }
    }
}

/// обрезка сцены: снизу и сверху ровно, по бокам с запасом — в показе ёлка стоит посередине, и свет у края веток не обрывается
private struct SceneBleed: Shape {
    func path(in r: CGRect) -> Path { Path(r.insetBy(dx: -r.width * StrandBox.bleed, dy: 0)) }
}

/// Линия на ёлке (р8): волнами по веткам этой ёлки, вертикальная мишура — тремя волнами на ярусах (StrandForm).
/// Волна зависит от места на ёлке, поэтому сдвинутая линия рисуется заново
private struct StrandPiece: View, Equatable {
    let strand: Strand
    let entry: Catalog.Entry
    let set: String
    let tree: String
    let shape: TreeShape
    let width: CGFloat
    let live: Bool
    @Environment(\.displayScale) private var scale

    static func == (a: StrandPiece, b: StrandPiece) -> Bool { a.strand == b.strand && a.set == b.set && a.tree == b.tree && a.width == b.width && a.live == b.live }

    var body: some View {
        if strand.path.count >= 2 {
            let walks = StrandForm.walks(strand.path, kind: strand.kind, shape: shape, split: !live)
            ZStack(alignment: .topLeading) {
                ForEach(walks.indices, id: \.self) { i in
                    StrandLayer(walk: walks[i], entry: entry, set: set, tree: tree, shape: shape, width: width, scale: scale, live: live, seed: strand.id.seed &+ i)
                }
            }
        }
    }
}

/// Холст одного куска линии (точки сцены)
private struct StrandLayer: View {
    let walk: LineWalk
    let entry: Catalog.Entry
    let set: String
    let tree: String
    let shape: TreeShape
    let width: CGFloat
    let scale: CGFloat
    let live: Bool
    let seed: Int

    var body: some View {
        let box = StrandBox.frame(walk.points, StrandBox.reach(entry, glow: true), width: width, grid: live ? 48 : 1 / scale), pixels = width * scale
        ZStack(alignment: .topLeading) {
            BoxCanvas(box: box) { x in
                // передние веточки ёлки — только у повешенной линии
                let cover = live ? nil : StrandArt.Cover.of(tree, shape: shape, width: width, pixels: pixels)
                if entry.tile != nil {
                    StrandArt.tinsel(walk, entry, set: set, width: width, pixels: pixels, live: live, cover: cover, in: x)
                } else {
                    // повешенная мигает: на холсте погасшие лампочки, горящие — слоем поверх
                    StrandArt.garland(walk, entry, set: set, width: width, layer: live ? .glow : .dark(LightLevel.home.dark), pixels: pixels, cover: cover, in: x)
                }
            }
            if !live, entry.light != nil {
                BulbLights(lines: [.init(walk: walk, entry: entry)], set: set, width: width, box: box, level: .home)
            }
        }
        // качается вокруг своей середины, хотя сам холст сдвинут
        .modifier(Sway(reach: live ? 0 : 0.8, seed: seed, anchor: box.width > 0 && box.height > 0 ? UnitPoint(x: 0.5 + box.minX / box.width, y: 0.5 + box.minY / box.height) : .center))
    }
}

/// Холст размером с рамку box; рисуют в нём в координатах сцены
struct BoxCanvas: View {
    let box: CGRect
    let draw: (CGContext) -> Void

    var body: some View {
        if box.width > 0, box.height > 0 {
            Canvas { c, _ in
                c.withCGContext { x in
                    x.translateBy(x: -box.minX, y: -box.minY)
                    draw(x)
                }
            }
            .frame(width: box.width, height: box.height)
            .offset(x: box.minX, y: box.minY)
        }
    }
}
