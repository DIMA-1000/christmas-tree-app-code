import SwiftUI

/// Панель рисовалки снизу. Существует, только пока открыта
struct MainPaint: View {
    @ObservedObject var model: EditorModel
    let layout: DecorLayout
    let lang: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            if model.painting {
                DrawPanel(model: model, size: CGSize(width: layout.size.width, height: layout.panelHeight), above: layout.looking(at: layout.stage(model.catalog.shape(model.tree), near: model.near)).panelCatch(model.catalog.shape(model.tree)), theme: .main, close: { model.closePaint() })
                    .offset(y: layout.size.height - layout.panelHeight).transition(.move(edge: .bottom))
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }
}
