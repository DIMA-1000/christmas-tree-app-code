import SwiftUI

/// р9 (владелец 24.12): снег показа после 3-2-1 и финала «С друзьями» двумя слоями — половина за ёлкой (ставится под ёлкой),
/// половина спереди (поверх ёлки и украшений, по самой ёлке). Количество уже ×2 и цвета р9 — внутри SnowCurtain / SnowKind.flakes.
/// Снег — только картинка: касаний не ловит, на места, данные ёлки и сервер не влияет. nil — снега нет
struct StageSnow: View {
    let kind: SnowKind?
    let size: CGSize
    let depth: SnowDepth

    var body: some View {
        ZStack(alignment: .topLeading) {
            // за ёлкой вырез не нужен: ёлка нарисована поверх и сама закрывает снег. Другой снег или слой — новый вид (старый убирается целиком)
            if let kind { SnowCurtain(kind: kind, size: size, hole: [], depth: depth).id(Pair(kind: kind, depth: depth)).transition(.opacity) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.5), value: kind)
    }

    private struct Pair: Hashable {
        let kind: SnowKind
        let depth: SnowDepth
    }
}
