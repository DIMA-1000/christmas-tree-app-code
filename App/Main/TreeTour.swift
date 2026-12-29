import SwiftUI

/// Один раз на зелёной ёлке: линия у подставки показывает на кнопки соседних ёлок. Касания не ловит
struct TreeTour: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var flow: MainFlow
    let layout: DecorLayout
    let lang: String
    @AppStorage("hint.tree") private var done = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if !done, model.tree == "modern", !model.painting, !model.lit, model.count == nil {
                // р9: на SE полоса между кнопками ёлок узкая (текст ломался по слогам) — там подсказка над кнопками ёлок, шириной 240
                let narrow = layout.swipeBelt.width < 200, w = min(240, layout.size.width - 16)
                let belt = narrow ? CGRect(x: (layout.size.width - w) / 2, y: layout.swipeBelt.minY - 140, width: w, height: 0) : layout.swipeBelt
                TourLine(belt: belt, y: narrow ? layout.prevTree.y - layout.treeKey.height / 2 + 4 : layout.turnArrowY, text: L("hint.tree")) { done = true }
                    .transition(.opacity)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .animation(.easeOut(duration: 0.3), value: done)
        .allowsHitTesting(false)
        .onChange(of: model.tree) { _, _ in done = true }
        .onChange(of: flow.fresh) { _, _ in done = false }
    }
}

private struct TourLine: View {
    let belt: CGRect
    /// высота стрелки ↔ под ёлкой: подсказка — сразу над ней
    let y: CGFloat
    let text: String
    let over: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var out = false

    var body: some View {
        let up = max(20, y - 8 - belt.minY)
        // стрелка ↔ под ёлкой теперь видна всегда (TurnArrow): здесь только подсказка над ней, она мягко покачивается
        ZStack(alignment: .topLeading) {
            Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                // не мельче 13: длинный язык — в 3 строки, а не мельче
                .multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10).padding(.vertical, 3)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .frame(width: belt.width, height: up, alignment: .bottom)
                .offset(y: out ? -3 : 0)
                .animation(still ? nil : .easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: out)
                .position(x: belt.midX, y: y - 8 - up / 2)
        }
        .onAppear { out = true }
        .task {
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            if !Task.isCancelled { over() }
        }
    }
}
