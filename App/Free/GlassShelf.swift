import SwiftUI

/// Фон шторки со стеклянным краем, как в «Записи экрана». Одна картинка лежит в два слоя: верхний начинается на 12 точек ниже края,
/// в этой полоске виден нижний, сдвинутый слой — рисунок на стыке ломается, как в толстом стекле.
/// Шторку тянут вниз — слои едут с разной скоростью, и край «играет». Без размытий
struct GlassShelf: View {
    let path: String
    /// на какую долю открыта шторка: отсюда видно, насколько её утянули вниз
    let share: CGFloat
    private static let edge: CGFloat = 12, proportion: CGFloat = 1851.0 / 850.0

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, pulled = max(0, g.frame(in: .global).maxY * 0.93 * share - g.size.height), shift = -14 - pulled * 0.25
            ZStack(alignment: .top) {
                Color(red: 0.70, green: 0.82, blue: 0.92)
                shelf(w).offset(y: shift - 6 - pulled * 0.12)
                shelf(w).offset(y: shift)
                    .frame(width: w, height: max(0, g.size.height - Self.edge), alignment: .top).clipped()
                    .padding(.top, Self.edge)
            }
            .frame(width: w, height: g.size.height, alignment: .top).clipped()
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }

    private func shelf(_ w: CGFloat) -> some View {
        ArtImage(path: path, points: w * Self.proportion, fill: true).frame(width: w, height: w * Self.proportion)
    }
}
