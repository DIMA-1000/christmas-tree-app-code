import SwiftUI

/// Полный экран ёлки с друзьями: от начала украшения до финала. Показывает B (FriendsCover), как только фаза не lobby.
/// Закрыли экран — палец, отправка, ролик, таймеры и картинки отпущены; неотправленное лежит в настройках и уйдёт при возврате
struct FriendsScreen: View {
    /// точки касаний — от верхнего края экрана
    static let space = "friends"

    @ObservedObject var store: FriendsStore
    let catalog: Catalog
    let close: () -> Void
    @StateObject private var play: FriendsPlay
    @StateObject private var film: FriendsFilm
    /// 23.12: фон и снег создателя — серверу для ролика у всех
    @ObservedObject private var back = SceneBack.shared
    @ObservedObject private var snow = SnowChoice.shared

    init(store: FriendsStore, catalog: Catalog, close: @escaping () -> Void) {
        self.store = store
        self.catalog = catalog
        self.close = close
        _play = StateObject(wrappedValue: FriendsPlay(store: store, catalog: catalog))
        _film = StateObject(wrappedValue: FriendsFilm())
    }

    var body: some View {
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            let lo = FriendsLayout(size: full, top: geo.safeAreaInsets.top, bottom: geo.safeAreaInsets.bottom)
            ZStack(alignment: .topLeading) {
                Color.black.frame(width: full.width, height: full.height)
                if let s = play.state {
                    if s.phase == .finished {
                        FriendsFinale(play: play, film: film, layout: lo, close: close).transition(.opacity)
                    } else {
                        FriendsDecorate(play: play, store: store, layout: lo, close: close).transition(.opacity)
                    }
                }
            }
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            .coordinateSpace(.named(Self.space))
            // раскладка — от самого верха экрана, а не от безопасной зоны
            .offset(y: -geo.safeAreaInsets.top)
        }
        .environment(\.layoutDirection, .leftToRight)
        // 23.12: ряд плиток рамки — у самого верхнего края, полоса часов его не закрывает
        .statusBarHidden(play.state?.phase == .decorating)
        .edgeBack { close() }
        .onAppear { play.start(); SceneLook.report() }
        .onChange(of: back.id) { _, _ in SceneLook.report() }
        .onChange(of: snow.kind) { _, _ in SceneLook.report() }
        .onDisappear {
            play.stop()
            film.drop()
        }
        .onChange(of: store.state, initial: true) { _, s in play.take(s) }
    }
}
