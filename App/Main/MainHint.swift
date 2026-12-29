import SwiftUI

/// Подсказка у верхнего края: повесить игрушку, провести линию. Каждая — пока человек этого не сделал
struct MainHint: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var flow: MainFlow
    let width: CGFloat
    /// свободное место: правее кнопок, левее ленты (координаты сцены)
    let left: CGFloat
    let right: CGFloat
    let y: CGFloat
    let lang: String
    @AppStorage("hint.toy") private var didToy = false
    @AppStorage("hint.line") private var didLine = false

    /// «ведите пальцем» постояла и ушла, чтобы не закрывать ёлку; у нового столбика — снова
    @State private var tired = ""

    private struct Tally: Equatable { let tree: String; let toys: Int; let lines: Int }

    var body: some View {
        ZStack {
            if let t = model.note ?? (model.painting ? nil : hint) {
                let w = max(80, min(width * 0.6, right - left))
                // у оси ёлки, но не дальше границ
                Plate(text: t).frame(width: w).position(x: max(left + w / 2, min(right - w / 2, CGFloat(model.catalog.shape(model.tree).cx) * width)), y: y)
            }
        }
        .allowsHitTesting(false)
        .task(id: strip) {
            let s = strip
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.3)) { tired = s } }
        }
        .onChange(of: Tally(tree: model.tree, toys: model.toys, lines: model.lines)) { a, b in
            if a.tree != b.tree { return }
            if b.toys > a.toys { didToy = true }
            if b.lines > a.lines { didLine = true }
        }
        .onChange(of: flow.lineAsk) { _, _ in didLine = false }
        .onChange(of: flow.toyAsk) { _, _ in didToy = false }
        .onChange(of: flow.fresh) { _, _ in didToy = false; didLine = false }
    }

    private var strip: String { model.tree + model.strip.rawValue }

    private var hint: String? {
        if model.warn || flow.finger || model.isDrawing || flow.auto || flow.closed { return nil }
        if !model.strip.hangs { return didLine || tired == strip ? nil : L("hint.line") }
        return didToy ? nil : L("hint.toy")
    }
}
