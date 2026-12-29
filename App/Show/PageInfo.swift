import SwiftUI

/// «i» справа вверху (владелец 23.12): полупрозрачная кнопка, касание — стеклянная шторка снизу на две трети экрана
/// с широкой прозрачной окантовкой: что значит каждая кнопка страницы. Закрывается свайпом вниз или вбок и касанием мимо
struct InfoKey: View {
    var disc: CGFloat = 36
    let action: () -> Void
    var body: some View {
        GlassKey(symbol: "info", label: "info.key", dark: true, flat: true, disc: disc, action: action)
            .opacity(0.82)
    }
}

/// Одна строка шторки «i»: кнопка, как она выглядит на странице, и что она делает
struct InfoLine: Identifiable {
    let id: String
    let face: AnyView

    init<V: View>(_ key: String, @ViewBuilder face: () -> V) {
        id = key
        self.face = AnyView(face())
    }

    /// кружок как у «‹», «i» и кнопок показа: тёмное стекло и значок
    static func disc(_ key: String, symbol: String, tint: Color = .white) -> InfoLine {
        InfoLine(key) {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 38, height: 38).glassDisc(dark: true, flat: true)
        }
    }

    /// кнопка с надписью, как TextKey
    static func text(_ key: String, title: String, filled: Bool = false) -> InfoLine {
        InfoLine(key) {
            Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(filled ? Theme.main.onAccent : Theme.main.ink)
                .padding(.horizontal, 10).frame(minHeight: 30)
                .background(Capsule().fill(filled ? Theme.main.accent : Theme.main.key))
        }
    }
}

/// Содержимое шторки: строки «кнопка — что делает», без заголовка; не влезло — прокручивается
struct PageInfo: View {
    let lines: [InfoLine]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(lines) { l in
                    HStack(alignment: .center, spacing: 14) {
                        l.face.frame(minWidth: 52, alignment: .center).fixedSize()
                        Text(L(l.id))
                            .font(.system(size: 17, weight: .regular))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("page.info")
    }
}

extension View {
    /// шторка «i» поверх страницы: under — снимок экрана в момент касания (сквозь окантовку видна страница)
    func pageInfo(_ shown: Binding<Bool>, under: UIImage?, lines: @escaping () -> [InfoLine]) -> some View {
        sheet(isPresented: shown) {
            PageInfo(lines: lines())
                .bottomSheet([.fraction(2.0 / 3)], under: under, wide: true) { shown.wrappedValue = false }
        }
    }
}
