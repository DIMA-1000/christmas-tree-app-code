import SwiftUI

/// Карточка с ответом: на день или для пары. Она же — картинка для сохранения
struct LuckCard: View {
    enum Kind { case day(Luck.Day), pair(Luck.Match) }
    let kind: Kind

    var body: some View {
        VStack(spacing: 12) {
            switch kind {
            case .day(let d): LuckDaily(day: d)
            case .pair(let m): LuckPair(match: m)
            }
            Text(L("luck.tomorrow")).font(FreeInk.font(14, .semibold)).foregroundStyle(FreeInk.text.opacity(0.6))
        }
        .padding(16).frame(maxWidth: .infinity).freePlate()
    }

    @MainActor
    func picture() -> UIImage? {
        let v = padding(18).frame(width: 390)
            .background(LinearGradient(colors: [Color(red: 0.98, green: 0.90, blue: 0.94), Color(red: 0.86, green: 0.92, blue: 1.0)], startPoint: .top, endPoint: .bottom))
            .environment(\.colorScheme, .light)
        let r = ImageRenderer(content: v)
        r.scale = 3
        r.isOpaque = true
        return r.uiImage
    }
}
