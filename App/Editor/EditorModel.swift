import SwiftUI

/// Что происходит на главном экране: столбик справа, выбранная вещь, показ, подсказки. Сама ёлка — в box, линия под пальцем — в live.
/// Действия разложены по файлам EditorModel+…
@MainActor
final class EditorModel: ObservableObject {
    let catalog: Catalog
    let store: DraftStore
    let box: SceneBox
    let live = LiveStroke()

    // MARK: коротко о ёлке — меняется редко, по нему живут кнопки
    @Published private(set) var tree: String
    @Published private(set) var canUndo = false
    @Published private(set) var isBare = true
    @Published private(set) var toys = 0
    @Published private(set) var lines = 0

    // MARK: столбик и рука
    @Published var selected: UUID?
    @Published var strip: DecorKind = .toy
    /// набор украшений столбика: nil — набор ёлки; «modern» — обычные, «retro» — ретро на любой ёлке (DecorGroup, 23.12)
    @Published var shelf: String?
    /// карточка в розовой рамке каждого столбика
    @Published var focus: [String: String] = [:]
    /// что «в руке»: следующее касание экрана вешает это. У пары сначала первая половинка, потом вторая
    @Published var armed = true
    /// пара: какая половинка следующая, что уже висит, промахи подряд (PairHand)
    @Published var pair = PairHand()
    var part: Int { pair.part }
    /// половинку взяли пальцем из руки: как было до этого — вдруг её не примут
    var grabbed: PairHand?
    /// 24.12: 2 промаха подряд с парой в руке — маленькая стрелка к паре вверху справа (3 секунды или до успешной постановки)
    @Published var pointPair = false
    var pointTask: Task<Void, Never>?
    /// ползунок размера: 0 — слева (старт), 1 — справа. Действует только на то, что повесят после
    @Published var slider = 0.0
    var scale: Double { DecorScale.factor(slider) }
    /// палец ведёт гирлянду или мишуру
    @Published var isDrawing = false
    /// ёлку-фото начали украшать — она крупно, во всю ширину экрана. Листнули на другую — снова целиком
    @Published var near = false
    /// ёлка-фото крупно: где игрушке можно висеть (не под лентой справа, не за краем). Ставит главный экран по своей раскладке
    var room: ((TreeShape) -> ((Double, Double, Double) -> Bool)?)?
    /// р6: где игрушке можно висеть по раскладке экрана: не под кнопками соседних ёлок и не под стеклом (x, y, ширина — доли сцены)
    var reach: ((TreeShape, Bool) -> (Double, Double, Double) -> Bool)?
    /// в какую сторону уезжает ёлка при свайпе
    var turn = 1
    /// картинки соседних ёлок заранее; coming — ёлка, которая сейчас готовится
    let warm = TreeWarm()
    var turnTask: Task<Void, Never>?
    var coming: String?

    // MARK: рисовалка
    @Published var painting = false
    @Published var brush: Brush = .rainbow
    @Published var color = 0
    @Published var erasing = false

    // MARK: показ, подсказки, сохранение
    /// отсчёт, потом показ: одна ёлка крупно на чёрном, огни и снег
    @Published var lit = false
    @Published var count: Int?
    @Published var saving = false
    @Published var note: String?
    /// плашка «нажмите и удерживайте ✕»
    @Published var warn = false

    var warnTask: Task<Void, Never>?
    var noteTask: Task<Void, Never>?
    var saveTask: Task<Void, Never>?
    var fadeTask: Task<Void, Never>?
    var showTask: Task<Void, Never>?
    var shotTask: Task<Void, Never>?
    /// открыто меню отправки: ушли в другое приложение и вернулись — показ на месте
    var sending = false
    /// без покупки: кисть не из первых трёх — вместо линии окно покупки
    var onLimit: () -> Void = {}
    static let showTime: UInt64 = 20
    static let lastTree = "tree.last"

    var state: SceneState { box.state }

    init(catalog: Catalog) {
        let store = DraftStore()
        let last = UserDefaults.standard.string(forKey: Self.lastTree)
        // последняя была особенная, а покупки нет — начинаем с первой обычной
        let id = catalog.trees.first { $0.id == last && !Self.isClosed($0.id, catalog) }?.id ?? catalog.trees.first { $0.extra != true }?.id ?? "modern"
        self.catalog = catalog
        self.store = store
        tree = id
        box = SceneBox(Self.open(id, catalog, store))
        mirror()
    }

    /// особенная ёлка, а приложение не куплено
    static func isClosed(_ id: String, _ c: Catalog) -> Bool { c.tree(id).extra == true && !Shop.shared.paid }

    static func open(_ id: String, _ c: Catalog, _ store: DraftStore) -> EditHistory {
        var h = store.load(id) ?? EditHistory(SceneState(tree: id))
        h.cleaned(c.cleaned)
        return h
    }

    /// любое изменение ёлки идёт через edit
    @discardableResult
    func edit<T>(_ f: (inout EditHistory) -> T) -> T {
        let r = box.change(f)
        mirror()
        return r
    }

    /// обновить «коротко о ёлке»: только то, что правда изменилось
    private func mirror() {
        let s = box.state
        if tree != s.tree { tree = s.tree }
        if canUndo != box.history.canUndo { canUndo = box.history.canUndo }
        if isBare != s.isBare { isBare = s.isBare }
        if toys != s.items.count { toys = s.items.count }
        if lines != s.strands.count { lines = s.strands.count }
    }

    // MARK: черновик

    func changed() {
        closer()
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            if !Task.isCancelled, let self { self.store.save(self.box.history, wait: false) }
        }
        keepFrame()
    }

    /// ёлку-фото начали украшать: плавно приближается. Палец уже поднят — линия и игрушка остаются на своих местах ёлки
    func closer() {
        guard !near, !lit, catalog.shape(tree).photo != nil else { return }
        withAnimation(.easeInOut(duration: 0.6)) { near = true }
    }

    /// снова вся ёлка: другая ёлка, возврат на главный экран
    func farther() { if near { near = false } }

    /// приложение уходит с экрана: незаконченный жест закрыт, черновик записан; ушло совсем — показ остановлен
    func flush(hide: Bool) {
        saveTask?.cancel()
        end()
        store.save(box.history, wait: true)
        if hide, !sending, lit || count != nil { stopShow() }
    }

    /// «удалить все данные»: черновики стёрты, ёлка голая
    func wipe() {
        for t in [saveTask, showTask, shotTask, fadeTask, warnTask, noteTask, turnTask, pointTask] { t?.cancel() }
        coming = nil
        saving = false
        store.wipe()
        selected = nil; painting = false; isDrawing = false; lit = false; count = nil; note = nil; warn = false; slider = 0; near = false
        focus = [:]; strip = .toy; shelf = nil; brush = .rainbow; color = 0; erasing = false
        live.strand = nil; live.scribble = nil; live.eraserAt = nil
        edit { [catalog, tree] in $0 = EditHistory(SceneState(tree: catalog.trees.first?.id ?? tree)) }
        arm()
    }
}
