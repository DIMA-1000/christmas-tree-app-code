import SwiftUI

/// Список языков с флагами — прокручивается внутри
struct LanguageList: View, Equatable {
    let current: Language
    let theme: Theme
    let choose: (Language) -> Void

    static func == (a: LanguageList, b: LanguageList) -> Bool { a.current == b.current && a.theme == b.theme }

    var body: some View {
        ScrollViewReader { r in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Language.all) { l in
                        LanguageRow(language: l, on: l == current, theme: theme) { choose(l) }.equatable().id(l.id)
                    }
                }
            }
            .frame(height: 220)
            .background(.black.opacity(0.18))
            .onAppear { r.scrollTo(current.id, anchor: .center) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Один язык: выбрали другой — перестраиваются только две строки
struct LanguageRow: View, Equatable {
    let language: Language
    let on: Bool
    let theme: Theme
    let action: () -> Void

    static func == (a: LanguageRow, b: LanguageRow) -> Bool { a.language == b.language && a.on == b.on && a.theme == b.theme }

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 12) {
                Text(language.flag).font(.system(size: 20))
                Text(language.name).font(.subheadline).foregroundStyle(theme.ink)
                Spacer(minLength: 8)
                if on { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.mark) }
            }
            .padding(.horizontal, 16).frame(height: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
