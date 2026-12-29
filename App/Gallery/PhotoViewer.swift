import SwiftUI

/// Снимок во весь экран: листается вбок; сохранить, отправить, удалить
struct PhotoViewer: View {
    @ObservedObject var store: GalleryStore
    let close: () -> Void
    @State private var id: String
    /// порядок запомнен при открытии: звёздочка переставляет полки, но не открытый снимок
    @State private var order: [String]
    @State private var round = 0
    @State private var ask = false
    /// уже закрывается: картинка гаснет
    @State private var leaving = false
    @State private var pages = PhotoPages()

    init(store: GalleryStore, id: String, close: @escaping () -> Void) {
        self.store = store
        self.close = close
        _id = State(initialValue: id)
        _order = State(initialValue: store.list.photos.map(\.id))
    }

    private var photo: GalleryList.Photo? { store.list.photos.first { $0.id == id } }

    var body: some View {
        ZStack {
            // тот же ровный тон, что у ёлки: стыков с картинкой не видно
            Color(hex: 0x1E1B22).ignoresSafeArea()
            PhotoPager(pages: pages, order: order, round: round, id: $id, star: { star($0) }, close: leave).ignoresSafeArea()
        }
        .overlay(alignment: .topLeading) { BackKey(action: leave).padding(.leading, 10).padding(.top, 2) }
        .overlay(alignment: .topTrailing) {
            if let p = photo { StarButton(on: p.star, size: 20, side: 48) { star(p.id) }.padding(.trailing, 8) }
        }
        .overlay(alignment: .bottom) {
            PhotoViewerBar(photo: photo, file: photo.map { store.url($0) }, leaving: leaving) { ask = true }.equatable().padding(.bottom, 10)
        }
        .alert(L("delete.ask"), isPresented: $ask) {
            Button(L("no"), role: .cancel) {}
            Button(L("yes"), role: .destructive) { remove() }
        }
        .onAppear { refresh() }
        .onChange(of: id) { _, _ in refresh() }
        .onDisappear { pages.stop() }
    }

    private func leave() {
        leaving = true
        close()
    }

    private func star(_ id: String) { Haptics.land(); store.toggle(id) }

    /// в памяти — открытый снимок и два соседних
    private func refresh() {
        let all = store.list.photos
        pages.show(GalleryList.window(order, around: id).compactMap { i in
            all.first { $0.id == i }.map { PhotoPages.Page(id: i, url: store.url($0), path: store.path($0)) }
        })
    }

    private func remove() {
        guard let p = photo else { return }
        // показать соседний снимок; больше нет — вернуться в галерею
        if let next = GalleryList.neighbour(of: p.id, in: order) {
            order.removeAll { $0 == p.id }
            id = next
            round += 1
        } else {
            leave()
        }
        withAnimation(.easeOut(duration: 0.2)) { store.remove(p) }
    }
}
