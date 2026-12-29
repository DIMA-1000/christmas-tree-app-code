import SwiftUI

/// Гирлянда и мишура пальцем
extension EditorModel {
    func strandBegin(_ p: LinePoint, _ e: Catalog.Entry) {
        guard state.strands.count < SceneState.maxStrands else { flash(L("tree.full")); return }
        selected = nil
        live.raw = [p]; live.drawn = 0
        live.strand = Strand(kind: strip, art: e.id, path: LinePath.pack(live.raw))
        live.parts = catalog.shape(tree).zones.isEmpty ? nil : []
        isDrawing = true
    }

    /// куски линии мимо нарисованных шаров и банта (у остальных ёлок — вся линия). id кусков постоянные: под пальцем ничего не мигает
    private func pieces(_ s: Strand, _ points: [LinePoint], ids: [UUID]? = nil) -> [Strand] {
        let shape = catalog.shape(tree)
        guard !shape.zones.isEmpty else { return [s] }
        return shape.outside(points).enumerated().map { i, p in
            var c = s
            c.path = LinePath.pack(p)
            if i > 0 { c.id = ids.map { i < $0.count ? $0[i] : UUID() } ?? UUID() }
            return c
        }
    }

    func strandMove(_ p: LinePoint) {
        guard var s = live.strand, let last = live.raw.last, last.distance(p) > 0.006 else { return }
        let limit = StrandSpec.soloLimit(s.kind)
        guard live.drawn < limit else { return }
        live.drawn += last.distance(p)
        live.raw.append(p)
        if live.drawn >= limit { Haptics.land() }
        let line = LinePath.simplify(LinePath.clipped(live.raw, to: limit), eps: 0.003)
        s.path = LinePath.pack(line)
        live.strand = s
        if let was = live.parts { live.parts = pieces(s, line, ids: was.map(\.id)) }
    }

    /// keep: false — это был свайп, линия не нужна
    func strandEnd(keep: Bool) {
        guard var s = live.strand else { return }
        let raw = live.raw
        if keep, LinePath.length(raw) > 0.05 {
            s.path = LinePath.finished(raw, limit: StrandSpec.soloLimit(s.kind))
            // 23.12: поверх другой гирлянды или мишуры (серое размытие) не ложится — как в «С друзьями».
            // р7 (п.20): задела чуть-чуть — мягко сдвигается к свободному месту рядом (не дальше Taken.linePull толщины)
            if let e = catalog.entry(s.kind, s.art, tree: tree) {
                let b = FriendsCells.band(e)
                guard let moved = Taken.nudge(path: s.path, band: b, in: takenLines(), reach: b.thick * Taken.linePull, kind: s.kind, shape: catalog.shape(tree)) else {
                    refuseTaken(); cancelStrand(); return
                }
                s.path = moved
            }
            // у ёлки-фото над шарами и бантом линии нет: остаются куски между ними, совсем короткие — не нужны
            let all = pieces(s, LinePath.unpack(s.path)).filter { LinePath.length(LinePath.unpack($0.path)) > 0.03 }.map { p -> Strand in
                var p = p
                p.path = LinePath.finished(LinePath.unpack(p.path), limit: StrandSpec.soloLimit(p.kind))
                return p
            }
            let room = max(0, SceneState.maxStrands - state.strands.count)
            if !all.isEmpty, edit({ $0.apply { $0.strands.append(contentsOf: all.prefix(room)) } }) { Haptics.land(); changed() }
        }
        cancelStrand()
    }

    func cancelStrand() {
        if live.strand != nil { live.strand = nil }
        if live.parts != nil { live.parts = nil }
        live.raw = []
        if isDrawing { isDrawing = false }
    }

    func moveStrand(_ id: UUID, from path: [Int], dx: Double, dy: Double) { edit { $0.live { $0.shift(id, from: path, dx: dx, dy: dy) } } }
}
