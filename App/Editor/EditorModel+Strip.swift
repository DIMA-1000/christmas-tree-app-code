import SwiftUI

/// Ёлка и столбик справа
extension EditorModel {
    /// соседняя ёлка; у каждой свои украшения. Сначала готовы все её картинки, потом она выезжает — сразу наряженная
    func turnTree(_ step: Int, done: @escaping () -> Void = {}) {
        // ёлка-фото крупно: сначала плавно отходит, потом листается
        if near, coming == nil {
            turnTask?.cancel()
            withAnimation(.easeInOut(duration: 0.3)) { near = false }
            turnTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 260_000_000)
                guard !Task.isCancelled, let self else { return }
                self.turnTask = nil
                self.turnTree(step, done: done)
            }
            return
        }
        // нажали ещё раз, пока та готовилась, — к следующей
        let next = catalog.neighbour(coming ?? tree, step)
        turnTask?.cancel(); turnTask = nil; coming = nil
        guard next != tree else { return }
        Haptics.tap()
        let h = Self.open(next, catalog, store), kind = strip, art = focus[next + "." + strip.rawValue]
        if warm.ready(h.state, catalog, strip: kind, focus: art) { go(next, step, done); return }
        coming = next
        turnTask = Task { [weak self] in
            guard let self else { return }
            await self.warm.load(h.state, self.catalog, strip: kind, focus: art)
            if Task.isCancelled { return }
            self.turnTask = nil; self.coming = nil
            self.go(next, step, done)
        }
    }

    private func go(_ next: String, _ step: Int, _ done: () -> Void) {
        end(); saveTask?.cancel()
        store.save(box.history, wait: false)
        selected = nil
        cancelStrand()
        // плитка слева может перескочить через несколько ёлок: сдвиг всё равно на одну ширину, в сторону шага
        turn = step < 0 ? -1 : 1
        near = false
        let h = Self.open(next, catalog, store)
        // спокойно, без рывка
        withAnimation(.easeInOut(duration: 0.7)) { edit { $0 = h } }
        arm()
        UserDefaults.standard.set(next, forKey: Self.lastTree)
        done()
        warmNext()
    }

    /// соседние ёлки готовятся заранее. Лишнее уходит из памяти само (ArtCache)
    func warmNext() {
        let around = [1, -1].map { catalog.neighbour(tree, $0) }, kind = strip
        warm.next({ [weak self] in
            guard let self else { return [] }
            return around.map { (Self.open($0, self.catalog, self.store).state, self.focus[$0 + "." + kind.rawValue]) }
        }, catalog, strip: kind)
    }

    func swipeStrip(_ step: Int) { openStrip(strip.swiped(step)) }

    /// кнопка слева: парные украшения; второе касание возвращает игрушки
    func openStrip(_ k: DecorKind) {
        Haptics.tap()
        let next = k == strip ? .toy : k
        guard next != strip else { return }
        withAnimation(.easeInOut(duration: 0.22)) { strip = next; selected = nil }
        arm()
    }

    /// у обычных и ретро на одной ёлке — своя карточка в рамке (DecorGroup)
    private func focusKey(_ k: DecorKind) -> String { tree + "." + k.rawValue + (k == .heart ? "" : away.map { "@" + $0 } ?? "") }

    func setFocus(_ art: String) { guard focus[focusKey(strip)] != art else { return }; focus[focusKey(strip)] = art; arm() }

    /// карточка в рамке (у новой ленты — та, с которой эта ёлка начинает)
    var focused: Catalog.Entry? {
        let list = cards
        return list.first { $0.id == focus[focusKey(strip)] } ?? (away == nil ? catalog.first(strip, tree: tree) : list.first)
    }
}
