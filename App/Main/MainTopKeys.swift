import SwiftUI

/// Левый столбик (как в «С друзьями»): «‹», под ним 5 кнопок снега и подарок (столбик шириной ровно с «‹»); правее «‹», вторым столбиком у макушки —
/// сохранить · «убрать всё» · шаг назад (р8: под высоким столбиком снега они ложились бы на ветки);
/// над стеклянной полосой в углах — кнопки соседних ёлок и стрелка ↔. р8 (владелец 24.12): столбика плиток ёлок у макушки нет — ёлки листают только внизу
/// (свайп под ёлкой и кнопки соседних ёлок). Кнопки слева никогда не тают до невидимых: всегда полупрозрачные, но видны (Wake)
struct MainTopKeys: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var flow: MainFlow
    let layout: DecorLayout
    let lang: String
    @ObservedObject private var shop = Shop.shared
    /// яркость кнопки, которой сейчас нечего делать: бледнее, но хорошо видна (р8)
    private static let idle = 0.7

    var body: some View {
        // р8: палец несёт игрушку или ведёт линию — кнопки слева не пропадают, а стоят полупрозрачными и касаний не ловят
        let busy = flow.finger || model.isDrawing, quiet = model.painting || model.lit
        ZStack(alignment: .topLeading) {
            // все три всегда на своих местах: нажимать нечего — кнопка бледнее, но не пропадает и хорошо видна
            if !quiet {
                GlassKey(symbol: "square.and.arrow.down", label: "save", dark: true, flat: true, disc: layout.topDisc, action: { flow.save() })
                    .disabled(model.isBare)
                    .fades(flow.wake, full: model.isBare ? Self.idle : 1, low: busy).position(layout.save).transition(.opacity)
            }
            GlassKey(symbol: "arrow.uturn.backward", label: "undo", dark: true, flat: true, disc: layout.topDisc) { flow.undo() }
                .buttonRepeatBehavior(.enabled)
                // тонкая зелёная полоска внутри: её ищут чаще остальных
                .overlay { Circle().strokeBorder(Color(hex: 0x86D993).opacity(0.75), lineWidth: 1.2).frame(width: layout.topDisc - 6, height: layout.topDisc - 6).allowsHitTesting(false) }
                .disabled(!model.canUndo)
                .fades(flow.wake, full: model.canUndo ? 1 : Self.idle, low: busy).position(layout.undo)
            HoldKey(label: "clear", flat: true, disc: layout.topDisc, short: { flow.stopAuto(); model.warnClear() }, done: { flow.clear() })
                .disabled(model.isBare)
                // бледный крестик касание не пропускает: под ним ёлка
                .background { Color.clear.contentShape(Circle()).onTapGesture {} }
                .fades(flow.wake, full: model.isBare ? Self.idle : 1, low: busy).position(layout.trash).zIndex(1)
            // назад, к вопросу «Как будем украшать ёлку?»
            if !quiet {
                BackKey(disc: layout.topDisc) { flow.toStart() }
                    .fades(flow.wake, low: busy).position(layout.back).transition(.opacity)
            }
            // scene: прямо под «‹» и ровно его ширины — 5 кнопок снега (розовый, блестящий, белый, синий, без снега) и подарок с цифрой фона, как в «С друзьями»
            if !quiet {
                // непрозрачные всегда: не тускнеют вместе с остальными кнопками
                SceneColumn(side: layout.sceneSide, disc: layout.snowDisc, gift: model.catalog.shape(model.tree).photo == nil)
                    .position(x: layout.sceneColumnX, y: layout.sceneColumnTop + layout.sceneColumnRect.height / 2).transition(.opacity)
            }
            // соседние ёлки: крупные, непрозрачные, не бледнеют; между ними под ёлкой — тонкая стрелка ↔ (владелец 23.12)
            if !quiet, !busy {
                TurnArrow(layout: layout).transition(.opacity)
                key(-1).position(layout.prevTree).transition(.opacity)
                key(1).position(layout.nextTree).transition(.opacity)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        // пока палец на ёлке, кнопки касаний не ловят: под ними ёлка
        .allowsHitTesting(!busy)
        .accessibilityHidden(model.lit)
        // долго вели пальцем и отпустили — кнопки возвращаются яркими
        .onChange(of: busy) { _, b in if !b { flow.wake.touch() } }
        .animation(.easeOut(duration: 0.18), value: quiet)
        .animation(.easeOut(duration: 0.18), value: busy)
        .animation(.easeOut(duration: 0.18), value: model.canUndo)
        .animation(.easeOut(duration: 0.18), value: model.isBare)
    }

    private func key(_ step: Int) -> some View {
        let id = model.catalog.neighbour(model.tree, step)
        return TreeKey(tree: id, photo: model.catalog.shape(id).photo != nil, right: step > 0, locked: model.catalog.tree(id).extra == true && !shop.paid, layout: layout) { flow.turn(step) }
    }
}
