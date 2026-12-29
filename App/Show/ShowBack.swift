import SwiftUI

/// Фон на показе: что выбрано и открыт ли столбик у подарка. Столбик сам сворачивается через 2 секунды после касания
@MainActor
final class ShowBack: ObservableObject {
    static let none = "none"
    /// перечёркнутый кружок (без фона), за ним ретро-комната — она стоит с самого начала
    static let all = [none] + Backdrop.all
    private static let key = "show.back"

    /// карточка в рамке
    @Published private(set) var pick: String
    /// фон за ёлкой: меняется, когда лента остановилась, а не на каждой карточке по пути
    @Published private(set) var shown: String
    @Published private(set) var open = false
    /// пока «Auto» листает сам, экран не гаснет
    @Published var auto = false { didSet { UIApplication.shared.isIdleTimerDisabled = auto } }
    let cards = all.map { Catalog.Entry(id: $0) }

    private weak var model: EditorModel?
    /// палец на ленте
    private var held = false
    /// закрытый фон, из-за которого открылось окно покупки: купили — встанет сам
    private var wanted: String?
    private var swap: Task<Void, Never>?
    private var fold: Task<Void, Never>?

    init(_ m: EditorModel) {
        let last = UserDefaults.standard.string(forKey: Self.key) ?? ""
        let id = Self.all.contains(last) && Self.allowed(last) ? last : Self.all[1]
        model = m
        pick = id
        shown = id
        // 23.12: фон за ёлкой при украшении (подарок с цифрой) — показ начинается с него же
        SceneBack.shared.show = self
    }

    /// подарок с цифрой сменил фон за ёлкой
    func follow(_ new: String) {
        guard shown != new || pick != new else { return }
        swap?.cancel()
        pick = new
        shown = new
    }

    /// купили или начали бесплатные дни: ставим то, что выбирали
    private func grant() {
        guard let id = wanted, Self.allowed(id) else { return }
        swap?.cancel()
        put(id)
        if pick != id { pick = id }
    }

    private func put(_ id: String) {
        wanted = nil
        guard shown != id else { return }
        shown = id
        UserDefaults.standard.set(id, forKey: Self.key)
        // выбранный на показе фон стоит и за ёлкой при украшении («без фона» — только на показе)
        if id != Self.none { SceneBack.shared.set(id) }
    }

    /// без покупки: «без фона» и первые три
    static func isFree(_ id: String) -> Bool { id == none || TrialClock.open((all.firstIndex(of: id) ?? 1) - 1, start: 0, count: all.count - 1) }
    private static func allowed(_ id: String) -> Bool { !Shop.shared.limited || isFree(id) }

    static func path(_ id: String) -> String? { id == none ? nil : "show/" + id }

    func choose(_ id: String) {
        guard Self.all.contains(id) else { return }
        let moved = pick != id
        if moved { pick = id }
        swap?.cancel()
        swap = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled, let self else { return }
            guard Self.allowed(id) else {
                // лента постояла на закрытом фоне — окно покупки; проехали мимо — ничего
                if !self.auto { try? await Task.sleep(nanoseconds: 450_000_000); if !Task.isCancelled, !self.held, self.open { self.wanted = id; self.model?.onLimit() } }
                return
            }
            guard self.shown != id else { return }
            self.put(id)
        }
        if open, !auto, !held, moved { foldLater(2.3) }
    }

    /// покупка изменилась (ShopWatch): купили — встаёт выбранный фон; дни кончились, а стоит закрытый — обратно ретро-комната
    func settle() {
        grant()
        SceneBack.shared.settle()
        guard !Self.allowed(shown) else { return }
        pick = Self.all[1]; shown = Self.all[1]
    }

    /// коснулись подарка
    func toggle() {
        if open { close(); return }
        wanted = nil
        model?.holdShow()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) { open = true }
        foldLater(4)
    }

    func touched() {
        held = true
        wanted = nil
        fold?.cancel()
        if auto { auto = false }
    }

    func released() {
        held = false
        // закрытый фон держали пальцем и отпустили
        if open, !auto, !Self.allowed(pick) { choose(pick) }
        if open { foldLater(2) }
    }

    func toggleAuto() {
        auto.toggle()
        if auto { fold?.cancel() } else { foldLater(2) }
    }

    private func foldLater(_ seconds: Double) {
        fold?.cancel()
        fold = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { self?.close() }
        }
    }

    /// столбик — обратно в подарок, показ идёт дальше
    func close() {
        held = false
        fold?.cancel()
        if auto { auto = false }
        // в рамке остаётся то, что правда стоит за ёлкой
        if !Self.allowed(pick) { pick = shown }
        guard open else { return }
        withAnimation(.easeInOut(duration: 0.28)) { open = false }
        model?.runShow()
    }

    func wipe() {
        swap?.cancel()
        wanted = nil
        close()
        pick = Self.all[1]
        shown = Self.all[1]
        SceneBack.shared.reset()
    }
}
