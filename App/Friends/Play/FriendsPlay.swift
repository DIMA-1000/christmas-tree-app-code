import SwiftUI

/// Игрушка, которую палец несёт по ёлке, и те, что улетают обратно в полосу. Слушает только слой игрушек
@MainActor
final class FriendsCarry: ObservableObject {
    @Published var item: DecorItem?
    /// отпустить здесь можно: на ёлке и место свободно
    @Published var ok = true
    @Published var flying: [DecorItem] = []
}

/// Экран украшения: моя рука (полоса), моё на ёлке, отправка на сервер. Сама ёлка рисуется родным движком (SceneView и его части).
/// Действия разложены по файлам FriendsPlay+…
@MainActor
final class FriendsPlay: ObservableObject {
    let catalog: Catalog
    let store: FriendsStore
    let live = LiveStroke()
    let carry = FriendsCarry()

    @Published private(set) var state: FriendsState?
    /// моё на ёлке: принятое сервером и то, что ещё в пути, и верхушка (FriendsScene.mine). Чужое до финала — только серым (владелец 24.12, 04:50)
    @Published private(set) var toys: [DecorItem] = []
    @Published private(set) var lines: [Strand] = []
    /// полоса: что ещё не повешено
    @Published private(set) var hand: [FriendsPiece] = []
    @Published var picked: String? { didSet { if picked != oldValue { retake() } } }
    @Published private(set) var spots = FriendsSpots()
    /// занятые места чужих вещей — серое размытие на ёлке (FriendsScene.shade; своё видно само, без серого). Владелец 24.12: видно всегда, пока украшают, не только пока несёшь игрушку;
    /// вид того, что в руке, — ярче, другой — слабее; ширина — сами клетки вещи (FriendsSpots)
    @Published private(set) var shade: [TakenInput] = []
    @Published private(set) var note: String?
    /// палец ведёт линию: чужие линии видны ярче
    @Published private(set) var drawing = false

    /// всё занятое (и моё): по нему телефон заранее видит «место занято» (игрушки — четверть, линии — треть, как сервер)
    var busyToys = FriendsMask(), busyLines = FriendsMask()
    /// р10 (владелец 24.12 19:30): серое чужое место — ровно то, что видно серым (spots): туда ни игрушку, ни линию, ни одной клетки
    var hard = FriendsMask()
    var outbox = FriendsOutbox()
    /// место ёлки на экране и середина полосы (точки экрана)
    var frame = CGRect.zero
    /// р6: кнопки и плитки поверх нижних веток (точки экрана) — туда не вешаем
    var shut: [CGRect] = []
    var stripPoint = CGPoint.zero
    var hinted: Set<Bool> = []

    var sender: Task<Void, Never>?
    /// номер запуска отправки
    var run = 0
    var noteTask: Task<Void, Never>?
    /// экран открыт: отправка идёт; закрыли — останавливается сама
    var open = false
    /// что несёт палец (uid)
    @Published var carrying: String?
    /// 23.12: свободный выбор — то, что выбрано в панели (сервер после выкладки)
    var palette = FriendsPalette()
    /// открытая из 9 кнопок и плитка в рамке (панель FriendsControls) — своё у каждого
    let choice = FriendsChoice()
    /// счётчик «9/10»: сколько моих ещё осталось и сколько выдано
    @Published private(set) var left = 0
    @Published private(set) var quota = 0
    /// р7 (п.22): ёлка, о которой уже сказали серверу «места нет», и идущая проверка (FriendsPlay+Full)
    var fullSent: String?
    var fullTask: Task<Void, Never>?

    static let saved = "friends.outbox"

    init(store: FriendsStore, catalog: Catalog) {
        self.store = store
        self.catalog = catalog
        if let d = UserDefaults.standard.data(forKey: Self.saved), let b = try? JSONDecoder().decode(FriendsOutbox.self, from: d) { outbox = b }
        take(store.state)
    }

    /// сервер принимает свободный выбор
    var free: Bool { state?.free == true }

    var fit: FriendsFit? { state.map { FriendsFit(shape: catalog.shape($0.tree), total: $0.total) } }
    var set: String { catalog.tree(state?.tree ?? "modern").set }
    var decorating: Bool { state?.phase == .decorating }
    /// всё своё повесил и сервер это знает — ждём друзей
    var waiting: Bool { decorating && hand.isEmpty && outbox.isEmpty && carrying == nil }
    /// сколько повешено из всех: своё в пути — уже в счёте
    var hung: Int { min(state?.total ?? 0, (state?.hung ?? 0) + outbox.list.count) }

    func entry(_ p: FriendsPiece) -> Catalog.Entry? {
        guard let t = state?.tree else { return nil }
        return p.kind.hangs ? catalog.hanging(p.art, tree: t) : catalog.entry(p.kind, p.art, tree: t)
    }

    var pickedPiece: FriendsPiece? { hand.first { $0.uid == picked } }

    /// новое состояние с сервера
    func take(_ s: FriendsState?) {
        guard let s else { return }
        if outbox.tree != s.id { outbox = FriendsOutbox(tree: s.id) }
        outbox.settle(s)
        keep()
        state = s
        if s.phase != .decorating { stopTouch() }
        rebuild()
        pump()
    }

    /// пересчитать моё на ёлке, полосу и пятна; публикуется только то, что правда изменилось
    func rebuild() {
        guard let s = state else { return }
        // моё и верхушка (её видят все: её может сменить любой; outbox — моё в пути, его верхушка новее). Чужое — сюрприз до финала, только серым
        let mine = FriendsScene.mine(s, outbox: outbox.list)
        let scene = FriendsScene.scene(tree: s.tree, mine, catalog: catalog)
        if scene.items != toys { toys = scene.items }
        if scene.strands != lines { lines = scene.strands }
        // осталось: по серверу минус то, что ещё в пути
        let rest = max(0, (s.left ?? s.hand.count) - outbox.list.count)
        let given = max(rest, s.quota ?? (s.hand.count + s.placements.filter { $0.no == s.me.no }.count))
        if rest != left { left = rest }
        if given != quota { quota = given }
        let h: [FriendsPiece]
        if s.free == true {
            palette.fit(tree: s.tree, limited: Shop.shared.friendsLimited, catalog: catalog)
            // ничего не выбрано (начало, другая ёлка, покупку вернули) — плитка в рамке открытой кнопки, а закрытая — обычные игрушки
            if palette.slot == nil {
                let g = choice.group.locked && Shop.shared.friendsLimited ? DecorGroup.toy : choice.group
                let e = g == choice.group ? choice.focused(catalog, tree: s.tree) : catalog.entries(g.kind, tree: s.tree, set: g.set).first
                if let e { palette.choose(g.kind, e, catalog: catalog) }
            }
            h = rest > 0 && s.phase == .decorating ? palette.pieces : []
        } else {
            h = outbox.hand(s)
        }
        if h != hand { hand = h }
        if picked == nil || !h.contains(where: { $0.uid == picked }) { picked = h.first?.uid }
        // занятые клетки всех: сервер шлёт их сразу после каждой повешенной вещи (рассылка не позже 300 мс) — серое появляется у всех сразу
        let z = FriendsScene.zones(s, mine: mine)
        // р10 (владелец 24.12 19:30): на сером чужом месте нельзя ничего — ни игрушку на чужую мишуру, ни мишуру по чужим игрушкам и линиям,
        // ни одной клетки (р9 пускал четверть игрушки и треть линии — мишура проходила по серому). На своём — можно: своё только в busy
        busyToys = z.toys; busyLines = z.lines; hard = z.others.toys.union(z.others.lines)
        if z.others != spots { spots = z.others }
        retake()
        checkFull()
    }

    /// серое размытие занятых мест: ровно занятые клетки (игрушки — по их ширине, гирлянда и мишура — по толщине) ЧУЖИХ вещей (spots).
    /// Своё видно само — серого вокруг него нет (владелец 24.12: серый ореол из-под своей мишуры делал её «прозрачной»).
    /// Вид того, что в руке, — заметнее (поверх), другой вид — слабее. Публикуется, только когда правда изменилось: картинка пересчитывается лишь тогда
    func retake() {
        let t = FriendsScene.shade(toys: spots.toys, lines: spots.lines, holdingToy: pickedPiece.map(\.kind.hangs) ?? true, decorating: decorating)
        if t != shade { shade = t }
    }

    func keep() {
        if let d = try? JSONEncoder().encode(outbox) { UserDefaults.standard.set(d, forKey: Self.saved) }
    }

    // MARK: полоса

    func pick(_ uid: String) {
        guard picked != uid else { return }
        Haptics.tap()
        picked = uid
        hintOnce()
    }

    /// подсказка — один раз на вид: игрушки и линии
    func hintOnce() {
        guard let p = pickedPiece, hinted.insert(p.kind.hangs).inserted else { return }
        say(L(p.kind.hangs ? "friends.hint.toy" : "friends.hint.line"), for: 3.2)
    }

    /// после повешенного — следующая карточка полосы (выбранная стоит первой, за ней остальные по порядку)
    func pickNext(after uid: String) {
        picked = hand.first { $0.uid != uid && $0.uid != carrying }?.uid
    }

    func say(_ text: String, for seconds: Double = 2.2) {
        noteTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { note = text }
        noteTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.3)) { self?.note = nil } }
        }
    }

    func setDrawing(_ on: Bool) { if drawing != on { drawing = on } }

    /// 23.12: выбрали в панели (кнопка или плитка в рамке) — это и вешается касанием ёлки
    func choose(_ kind: DecorKind, _ e: Catalog.Entry) {
        guard free, carrying == nil, live.strand == nil, let s = state else { return }
        // только что купили — ретро и сердечки уже открыты
        palette.fit(tree: s.tree, limited: Shop.shared.friendsLimited, catalog: catalog)
        guard palette.choose(kind, e, catalog: catalog) else { return }
        rebuild()
        hintOnce()
    }

    // MARK: ёлка у всех (23.12)

    func nextTree(paid: Bool) -> String? { state.flatMap { FriendsTrees.next($0, catalog, paid: paid) } }

    func switchTree(paid: Bool) {
        guard let n = nextTree(paid: paid) else { return }
        Task { [weak self] in
            do { try await self?.store.setTree(n) } catch { self?.say((error as? FriendsError ?? .server).text) }
        }
    }

    // MARK: экран

    func start() {
        open = true
        hintOnce()
        pump()
    }

    /// экран закрыли: палец, подсказки и отправка отпущены; неотправленное лежит в настройках
    func stop() {
        open = false
        stopTouch()
        stopSending()
        noteTask?.cancel()
        keep()
    }
}
