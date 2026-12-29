import SwiftUI

/// Галерея: полки по 3 в ряд. Готовая ёлка ложится сюда сама; пустая плитка с прозрачным плюсиком — добавить своё: камера или фото.
/// Живёт в окне снизу на две трети (фон — стекло окна): прокрутка вверх вытягивает его, вниз за полоску — закрывает.
/// Касание открывает снимок на весь экран телефона, двойное касание или звёздочка — в избранное наверх.
/// Здесь только раскладка: корень не подписан ни на список, ни на загрузку — за ними следят части
struct GalleryScreen: View {
    let store: GalleryStore
    let theme: Theme
    let close: () -> Void
    @State private var open: Shot?
    @State private var intake: GalleryIntake

    /// снимок, открытый на весь экран
    private struct Shot: Identifiable { let id: String }

    init(store: GalleryStore, theme: Theme, close: @escaping () -> Void) {
        self.store = store
        self.theme = theme
        self.close = close
        _intake = State(initialValue: GalleryIntake(store))
    }

    var body: some View {
        GalleryGrid(store: store, intake: intake) { open = Shot(id: $0) }
            .overlay(alignment: .topLeading) { BackKey(action: close).padding(.leading, 10).padding(.top, 12) }
            .overlay { IntakeLayer(intake: intake) }
            .fullScreenCover(item: $open) { s in
                PhotoViewer(store: store, id: s.id) { open = nil }
                    .environment(\.layoutDirection, .leftToRight).environment(\.colorScheme, .dark).preferredColorScheme(.dark)
            }
            .environment(\.layoutDirection, .leftToRight)
            // закрыли: картинки галереи из памяти убраны, выбранные фото догружаются (камера или снимок поверх — ещё не закрыли)
            .onAppear { intake.shown = true }
            .onDisappear {
                guard !intake.shooting, open == nil else { return }
                intake.shown = false
                for p in ["file:", "gallery/"] { ArtStore.shared.drop(p) }
            }
    }
}

/// Полки: фото, за ними пустые плитки. Обновляется только при изменении списка
struct GalleryGrid: View {
    @ObservedObject var store: GalleryStore
    let intake: GalleryIntake
    let open: (String) -> Void
    private static let gap: CGFloat = 4

    /// плитка 3:4 при трёх в ряд
    static func cell(_ width: CGFloat) -> CGSize {
        let w = ((width - gap * 4) / 3).rounded(.down)
        return CGSize(width: w, height: (w * 4 / 3).rounded())
    }

    var body: some View {
        GeometryReader { geo in
            let s = Self.cell(geo.size.width), gap = Self.gap
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(s.width), spacing: gap), count: 3), spacing: gap) {
                    ForEach(store.list.photos) { p in
                        GalleryTile(photo: p, path: store.path(p), size: s, open: { open(p.id) }, star: { star(p.id) }).equatable()
                    }
                    ForEach(0..<empty(s.height, geo.size.height), id: \.self) { i in
                        BlankTile(size: s, shoot: { intake.shoot() }, pick: { intake.picking = true }).equatable().accessibilityHidden(i > 0)
                    }
                }
                .padding(.top, 62).padding(.bottom, 24)
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.list.photos)
            }
            .scrollIndicators(.hidden)
        }
    }

    /// пустых плиток столько, чтобы экран был заполнен рядами и всегда оставалось место хотя бы в одном ряду
    private func empty(_ h: CGFloat, _ height: CGFloat) -> Int {
        // р7: окно ещё не встало (ширина почти 0, шаг ряда 0 или меньше) — деление дало бы бесконечность, а Int(…) уронил бы приложение
        let row = h + Self.gap, rows = height / row
        guard row > 0, rows.isFinite else { return GalleryList.blanks(photos: store.list.photos.count, rows: 1) }
        return GalleryList.blanks(photos: store.list.photos.count, rows: Int(min(200, max(0, rows)).rounded(.up)))
    }

    private func star(_ id: String) { Haptics.land(); store.toggle(id) }
}
