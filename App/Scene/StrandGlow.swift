import SwiftUI

/// Гирлянды показа: провод и погасшие лампочки на холсте, горящие — слоем поверх, в полную силу.
/// Линии, чьи рамки пересекаются, лежат на общем холсте; рамки разных холстов не касаются, поэтому памяти уходит не больше, чем на одну сцену
struct StrandGlow: View {
    let strands: [Strand]
    let catalog: Catalog
    let tree: String
    let width: CGFloat
    @Environment(\.displayScale) private var scale

    var body: some View {
        let set = catalog.tree(tree).set, pixels = width * scale, shape = catalog.shape(tree)
        // р8: провод волнами по веткам (StrandForm), местами под передними веточками
        let all = strands.flatMap { s in
            catalog.entry(s.kind, s.art, tree: tree).map { e in StrandForm.walks(s.path, kind: s.kind, shape: shape).map { BulbLights.Line(walk: $0, entry: e) } } ?? []
        }
        let groups = StrandBox.groups(all.map { StrandBox.inside(StrandBox.frame($0.walk.points, StrandBox.reach($0.entry, glow: true), width: width, grid: 1 / scale), width: width) })
        ZStack(alignment: .topLeading) {
            ForEach(0..<groups.count, id: \.self) { g in
                BoxCanvas(box: groups[g].box) { x in
                    let cover = StrandArt.Cover.of(tree, shape: shape, width: width, pixels: pixels)
                    for i in groups[g].members {
                        StrandArt.garland(all[i].walk, all[i].entry, set: set, width: width, layer: .dark(LightLevel.show.dark), pixels: pixels, cover: cover, in: x)
                    }
                }
            }
            BulbLights(lines: all, set: set, width: width, box: CGRect(x: 0, y: 0, width: width, height: width / CGFloat(TreeShape.sceneAspect)), level: .show)
        }
    }
}
