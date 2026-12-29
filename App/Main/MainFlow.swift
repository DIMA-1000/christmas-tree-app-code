import SwiftUI

/// Страницы поверх ёлки: галерея, Free и окна снизу. Слушает только корень
@MainActor
final class Pages: ObservableObject {
    @Published var sheet: AppSheet?
    @Published var gallery = false
    @Published var free = false
    /// шестерёнка закрывается, за ней — «Бесплатные приложения»
    var toFree = false
    /// снимок экрана под окном снизу: его видно сквозь стекло
    var under: UIImage?
    /// ёлка с друзьями: шторка (создать, код, комната) и полный экран украшения
    @Published var friends = false
    /// под полным экраном ёлку не видно: наклон игрушек ждёт (Tilt.cover)
    @Published var play = false { didSet { if play != oldValue { Tilt.shared.cover(play) } } }
    /// пришла ссылка на другую ёлку, а эта ещё идёт: сначала вопрос
    @Published var swap: String?
    /// первый экран: вопрос «Как будем украшать ёлку?». При каждом открытии приложения — он
    @Published var start = Pages.first
    #if DEBUG
    /// автотест со снимками: «-solo» — сразу ёлка, без вопроса
    private static let first = !ProcessInfo.processInfo.arguments.contains("-solo")
    #else
    private static let first = true
    #endif
    /// код из ссылки: шторка входит сама
    @Published var link: String?
    /// окна закрываются, потом открывается нужное
    var opening: Task<Void, Never>?
    /// одна и та же ссылка приходит дважды (onOpenURL и onContinueUserActivity)
    var linked: (code: String, at: Date)?
}

/// Что происходит на главном экране, но не с самой ёлкой: палец, «Auto», улетающий снимок. Меняется редко
@MainActor
final class MainFlow: ObservableObject {
    let model: EditorModel
    let gallery: GalleryStore
    let pages = Pages()
    /// яркость кнопок поверх ёлки
    let wake = Wake()
    /// фон на показе
    let back: ShowBack

    /// палец держит игрушку: кнопки и лента уходят в тень
    @Published var finger = false
    /// пока «Auto» листает сам, экран не гаснет
    @Published var auto = false { didSet { UIApplication.shared.isIdleTimerDisabled = auto } }
    @Published var flying: UIImage?
    @Published var landed = false
    private var flight: Task<Void, Never>?
    /// коснулись карточки гирлянды — подсказка «проведите пальцем» показывается снова
    @Published var lineAsk = 0
    /// р7: коснулись карточки игрушки — она только выбрана, подсказка «коснитесь ёлки» показывается снова
    @Published var toyAsk = 0
    /// «удалить все данные» — подсказки с самого начала
    @Published var fresh = 0

    init(catalog: Catalog) {
        let m = EditorModel(catalog: catalog)
        model = m
        back = ShowBack(m)
        gallery = GalleryStore()
        // закрытое украшение (4-е и дальше любого вида), кисть или фон: шторка «откроются после квеста для друзей»
        m.onLimit = { [weak self] in Haptics.tap(); self?.show(.decor) }
        FriendsStore.shared.onAgain = { [weak self] in self?.newFriendsTree() }
    }

    /// ёлку сейчас трогают или её не видно — качаться незачем
    var busy: Bool {
        finger || model.isDrawing || model.painting || model.selected != nil || model.box.history.inGesture || pages.gallery || pages.free || pages.sheet != nil || pages.friends || pages.play
    }

    /// «Auto» гаснет от любого касания экрана и любой другой кнопки
    func stopAuto() { if auto { auto = false } }

    func show(_ s: AppSheet) { rest(); if pages.sheet == nil { pages.under = UnderSheet.take() }; pages.sheet = s }
    func openGallery() { rest(); pages.gallery = true }

    /// под открытой страницей ничего не работает
    func rest() {
        stopAuto()
        stopCount()
        model.closePaint()
    }

    /// другая ёлка: все встают одинаково, окна покупки здесь нет. На закрытой отсчёт 3-2-1 гаснет: показа у неё нет
    func turn(_ step: Int) {
        stopAuto()
        model.turnTree(step) { [weak self] in
            guard let self else { return }
            if self.closed { self.stopCount() }
        }
    }

    /// особая ёлка без покупки (квест и бесплатные дни её не открывают): смотреть можно, украшать нельзя
    var closed: Bool { EditorModel.isClosed(model.tree, model.catalog) }
    /// коснулись замочка или закрытой ёлки: шторка разовой покупки всего приложения
    func askTrees() { Haptics.tap(); show(.buy) }
    /// ёлку хотят украсить, снять или показать: закрыта — окно покупки
    private func mayTouch() -> Bool {
        if closed { askTrees(); return false }
        return true
    }

    /// покупки больше нет: ёлка остаётся на месте под замочком, начатое на ней закрывается
    func leaveExtra() {
        if closed {
            model.closePaint()
            if model.selected != nil { model.select(nil) }
            if model.lit || model.count != nil { model.stopShow() }
        }
    }

    /// без квеста и покупки — только первые три каждого вида, дальше шторка закрытых украшений
    /// controls (23.12, владелец): обычные украшения открыты все; ретро и сердечки — после разовой покупки или квеста
    /// р6: новым ретро и сердечки — только покупка; старым (до новой модели) первые три каждого вида открыты, как было
    func isOpen(_ e: Catalog.Entry) -> Bool {
        let shop = Shop.shared, g = model.group
        return !shop.limited || !g.locked || (shop.legacy && model.catalog.isFree(g.kind, e, tree: model.tree))
    }
    /// р6: у старого пользователя в этой кнопке есть открытые (первые три) — замочек и шторка не нужны, закрыты только остальные
    func partlyOpen(_ g: DecorGroup) -> Bool {
        guard Shop.shared.legacy else { return false }
        return model.catalog.entries(g.kind, tree: model.tree, set: g.set).contains { model.catalog.isFree(g.kind, $0, tree: model.tree) }
    }
    func allow(_ e: Catalog.Entry) -> Bool {
        guard mayTouch() else { return false }
        guard isOpen(e) else { Haptics.tap(); show(.decor); return false }
        return true
    }

    /// коснулись карточки в рамке
    func tapped(_ e: Catalog.Entry) {
        guard mayTouch() else { return }
        guard model.strip.hangs else { lineAsk += 1; return }
        if allow(e) { hold(e) }
    }

    /// р7 (владелец, сборка 50): касание карточки только выбирает — украшение «в руке» ждёт касания ёлки, место выбирает человек.
    /// Раньше выбранное само вешалось на свободную ветку
    func hold(_ e: Catalog.Entry) {
        guard model.focused?.id == e.id else { return }
        Haptics.tap()
        if !model.armed { model.arm() }
        toyAsk += 1
    }

    /// палец на ленте
    func touchedStrip() {
        stopAuto()
        if model.selected != nil { model.select(nil) }
    }

    func open(_ k: DecorKind) { stopAuto(); model.openStrip(k) }
    func paint() { stopAuto(); stopCount(); if model.painting || mayTouch() { model.paint() } }
    /// шёл отсчёт 3-2-1, а нажали другую кнопку: показа не будет
    private func stopCount() { if model.count != nil { model.stopShow() } }
    func undo() { stopAuto(); if mayTouch() { model.undo() } }
    func clear() { stopAuto(); if mayTouch() { model.clear() } }

    func light() {
        stopAuto()
        // погасить показ можно всегда
        if model.lit || mayTouch() { model.light() }
    }

    /// ёлка сразу ложится в галерею приложения: снимок улетает в её кнопку
    func save() {
        stopAuto()
        guard mayTouch() else { return }
        let begun = gallery.round
        model.save { [weak self] img in
            guard let self else { return }
            self.landed = false
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { self.flying = img }
            self.flight = Task {
                let ok = await self.gallery.add(img, since: begun)
                try? await Task.sleep(nanoseconds: 900_000_000)
                // r7: пока летел этот снимок, сохранили следующий — им управляет его полёт
                if Task.isCancelled || self.flying !== img { if !ok, !Task.isCancelled { self.model.flash(L("no.space")) }; return }
                withAnimation(.easeIn(duration: 0.4)) { self.landed = true }
                try? await Task.sleep(nanoseconds: 420_000_000)
                if self.flying === img { self.flying = nil }
                if !ok { self.model.flash(L("no.space")) }
            }
        }
    }

    /// r7: главный экран ушёл (первый экран): Auto, отсчёт и показ гаснут. Рисовалка и черновик остаются как были
    func leaveScreen() {
        stopAuto()
        if model.lit || model.count != nil { model.stopShow() }
    }

    /// приложение уходит с экрана; hide — ушло совсем, а не прикрыто Пунктом управления
    func pause(hide: Bool) {
        stopAuto()
        model.flush(hide: hide)
    }
}

extension MainFlow {
    /// «удалить все данные»: ёлки, снимки, настройки — приложение как только что установленное
    func wipe() {
        // снимок, который ещё рисуется или летит в галерею, тоже не нужен
        flight?.cancel(); flying = nil; landed = false
        back.wipe(); model.wipe(); gallery.wipe()
        // номер установки для ёлки с друзьями: сервер сотрёт всё, что знает под ним
        let dev = FriendsDevice.known
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        FriendsStore.shared.wipe(dev)
        // ретро-квест: галочки и подтверждения в памяти; последний ролик «С друзьями», который квест отправил бы
        RetroQuest.shared.reset()
        ShareProof.shared.reset()
        SnowChoice.shared.reset()
        try? FileManager.default.removeItem(at: FriendsFilm.lastURL)
        Shop.shared.restart()
        ArtStore.shared.trim()
        // копии отправленных картинок
        let fm = FileManager.default
        for f in (try? fm.contentsOfDirectory(at: fm.temporaryDirectory, includingPropertiesForKeys: nil)) ?? [] { try? fm.removeItem(at: f) }
        Lang.shared.choose(Language.device(Locale.preferredLanguages))
        // после смены ёлки: иначе подсказка «другая ёлка» считается выполненной
        Task { fresh += 1 }
        Haptics.ok()
    }
}
