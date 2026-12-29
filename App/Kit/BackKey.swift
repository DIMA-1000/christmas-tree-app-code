import SwiftUI
import UIKit

/// Одна «‹» на всех страницах (правило владельца 08.12): размер и вид — как у «‹» главного экрана (DecorLayout.topDisc),
/// плоское тёмное стекло, касание не меньше 44 точек. Главный экран, показ, галерея, фото, квест, «С друзьями»
struct BackKey: View {
    /// диаметр по экрану телефона: SE — 37, 12–13 — 40, большие — до 48
    static var disc: CGFloat { DecorLayout.topDisc(UIScreen.main.bounds.size) }
    var disc: CGFloat = BackKey.disc
    /// метка для автотестов: на странице поверх главного экрана своя, чтобы не путать с «‹» главного
    var id = "back"
    let action: () -> Void
    var body: some View {
        GlassKey(symbol: "chevron.left", label: "back", dark: true, flat: true, disc: disc, action: action)
            .accessibilityIdentifier(id)
    }
}
