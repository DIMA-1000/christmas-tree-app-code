import SwiftUI

/// Листание снимков вбок. Порядок страниц не меняется, пока снимок открыт
struct PhotoPager: View {
    @ObservedObject var pages: PhotoPages
    let order: [String]
    /// новая колода после удаления: страницы встают заново, картинка не перескакивает
    let round: Int
    @Binding var id: String
    let star: (String) -> Void
    let close: () -> Void
    @Environment(\.displayScale) private var scale

    var body: some View {
        GeometryReader { geo in
            // снизу — ряд кнопок, ёлку не закрывает
            let keys: CGFloat = geo.size.height < 700 ? 72 : 106
            TabView(selection: shown) {
                ForEach(order, id: \.self) { p in
                    PhotoPage(id: p, image: pages.images[p], size: geo.size, keys: keys) { star(p) }
                        .equatable()
                        .tag(p)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .id(round)
            .overlay(alignment: .leading) { edge }
            .onChange(of: geo.size, initial: true) { _, s in
                pages.fit(CGSize(width: s.width, height: s.height - keys), width: s.width, scale: scale)
            }
        }
    }

    /// уходящая колода не может вернуть удалённый снимок
    private var shown: Binding<String> { Binding(get: { id }, set: { v in if v != id, order.contains(v) { id = v } }) }

    /// полоска у левого края: свайп отсюда — «назад», а не предыдущий снимок
    private var edge: some View {
        Color.clear.frame(width: 28).contentShape(Rectangle())
            .onTapGesture(count: 2) { star(id) }
            .edgeBack(close)
            .accessibilityHidden(true)
    }
}

/// Одна страница; картинки нет — пустое место того же размера
struct PhotoPage: View, Equatable {
    let id: String
    let image: UIImage?
    let size: CGSize
    let keys: CGFloat
    let star: () -> Void

    nonisolated static func == (a: PhotoPage, b: PhotoPage) -> Bool { a.id == b.id && a.image === b.image && a.size == b.size && a.keys == b.keys }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else {
                Color.clear
            }
        }
        .padding(.bottom, keys)
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { star() }
    }
}
