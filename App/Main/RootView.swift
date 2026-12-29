import SwiftUI

/// Корень: ёлка, поверх — галерея, бесплатные приложения и окна снизу.
/// Состояние держит flow и на него здесь никто не подписан: движение пальца корень не трогает
struct RootView: View {
    @StateObject private var holder: FlowHolder

    /// создаёт flow один раз; сам ничего не публикует
    @MainActor
    private final class FlowHolder: ObservableObject {
        let flow: MainFlow
        init(_ c: Catalog) { flow = MainFlow(catalog: c); MemoryGuard.start(); Task { await ShareFile.sweep() } }
    }

    init(catalog: Catalog) { _holder = StateObject(wrappedValue: FlowHolder(catalog)) }

    var body: some View {
        Home(flow: holder.flow, pages: holder.flow.pages)
            .environment(\.colorScheme, .light)
            .modifier(PageStack(flow: holder.flow, pages: holder.flow.pages))
            .background { FriendsWatch(flow: holder.flow) }
            // ретро-квест пройден: салют поверх всего
            .overlay { QuestCover(pages: holder.flow.pages) }
            // ссылка [ссылка настроенного backend] QR или christmas-tree://t/<код> — сразу в ёлку
            .onOpenURL { u in if let c = FriendsCode.of(u) { holder.flow.link(c) } }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { a in if let u = a.webpageURL, let c = FriendsCode.of(u) { holder.flow.link(c) } }
            #if DEBUG
            // автотест со снимками: «-sheet decor | buy | quest» — шторка сразу после запуска
            .task { if let s = Demo.sheet { try? await Task.sleep(nanoseconds: 1_200_000_000); holder.flow.show(s) } }
            #endif
    }
}

private struct QuestCover: View {
    let pages: Pages
    @ObservedObject private var quest = RetroQuest.shared
    @ObservedObject private var proof = ShareProof.shared
    var body: some View {
        ZStack {
            if quest.party { QuestParty { withAnimation(.easeOut(duration: 0.25)) { quest.party = false } } }
        }
        // Япония и Корея: сервер подтвердил LINE или KakaoTalk — квест мог пройти; окно снизу закрыть, иначе салюта не видно
        .onChange(of: proof.confirmed) { _, _ in quest.proved { pages.sheet = nil } }
        // салют начался откуда угодно (страница квеста, возврат в приложение) — открытое окно снизу убрать, иначе салют под ним
        .onChange(of: quest.party) { _, on in if on { pages.sheet = nil } }
    }
}

/// Сначала вопрос «Как будем украшать ёлку?», после «Самостоятельно» — сама ёлка. Назад — «‹» или свайп от левого края
private struct Home: View {
    let flow: MainFlow
    @ObservedObject var pages: Pages

    var body: some View {
        ZStack {
            if pages.start {
                StartScreen(flow: flow) { flow.fromStart() }.transition(.opacity)
            } else {
                DecorateScreen(flow: flow).edgeBack { flow.toStart() }.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: pages.start)
    }
}

/// Страницы поверх ёлки. Закрылась — её картинки уходят из памяти
private struct PageStack: ViewModifier {
    let flow: MainFlow
    @ObservedObject var pages: Pages

    func body(content: Content) -> some View {
        content
            // из шестерёнки в «Бесплатные приложения»: второе окно открывается, когда первое ушло
            .sheet(item: $pages.sheet, onDismiss: {
                if pages.sheet == nil { pages.under = nil }
                if pages.toFree { pages.toFree = false; pages.free = true }
            }) { s in
                SheetBody(kind: s, theme: .main, under: pages.under, wipe: { flow.wipe() }, free: { pages.toFree = true; pages.sheet = nil }, go: { pages.sheet = $0 }, regular: { flow.useRegular() })
            }
            .sheet(isPresented: $pages.gallery, onDismiss: { ArtStore.shared.drop("file:"); flow.wake.touch() }) {
                GalleryScreen(store: flow.gallery, theme: .main) { pages.gallery = false }.bottomSheet(grow: true) { pages.gallery = false }
            }
            .sheet(isPresented: $pages.free, onDismiss: { ArtStore.shared.drop("free/"); ArtStore.shared.drop("date/") }) {
                FreeHub { pages.free = false }.environment(\.colorScheme, .light)
            }
            // ёлка с друзьями: шторка (создать, код, комната) и украшение во весь экран
            .sheet(isPresented: $pages.friends, onDismiss: { if pages.sheet == nil { pages.under = nil }; flow.wake.touch() }) {
                FriendsSheet(flow: flow, pages: pages)
            }
            .fullScreenCover(isPresented: $pages.play, onDismiss: { flow.wake.touch() }) {
                FriendsCover(flow: flow, pages: pages)
            }
    }
}
