import SwiftUI

/// Холст рисовалки поверх сцены: палец рисует или стирает, но не ниже нижних веток. Сам не подписан ни на что — перерисовывается только живая линия
struct DrawSurface: View {
    let model: EditorModel
    let width: CGFloat
    @GestureState private var down = false
    @State private var active = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle())
            LiveInk(live: model.live, width: width)
        }
        .frame(width: width, height: width / CGFloat(TreeShape.sceneAspect))
        .gesture(DragGesture(minimumDistance: 0)
            .updating($down) { _, s, _ in s = true }
            .onChanged { v in
                // не правее того, что видно в показе и на снимке
                let s = model.catalog.shape(model.tree), side = min(1, CGFloat(s.cx + s.far * s.width / 0.94)) * width
                let p = LinePoint(x: Double(min(v.location.x, side) / width), y: Double(v.location.y / width))
                // ниже веток линия кончается, вернулись выше — начинается новая
                guard v.location.y <= DecorLayout.inkFloor(s) * width / CGFloat(TreeShape.sceneAspect) else { stop(); return }
                if active { model.inkMove(p) } else { active = true; model.inkBegin(p) }
            }
            .onEnded { _ in stop() })
        .onChange(of: down) { _, on in if !on { stop() } }
        .onDisappear { stop() }
    }

    private func stop() { if active { active = false; model.inkEnd() } }
}

/// Линия под пальцем и кружок ластика
private struct LiveInk: View {
    @ObservedObject var live: LiveStroke
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let s = live.scribble { ScribblesView(scribbles: [s], width: width) }
            if let e = live.eraserAt {
                let d = CGFloat(Eraser.radius) * width * 2
                Circle().fill(.white.opacity(0.2)).overlay(Circle().stroke(.white, lineWidth: 1.5)).shadow(color: .black.opacity(0.4), radius: 1)
                    .frame(width: d, height: d).position(x: CGFloat(e.x) * width, y: CGFloat(e.y) * width)
            }
        }
        .allowsHitTesting(false)
    }
}
