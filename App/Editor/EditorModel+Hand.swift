import SwiftUI

/// Выбор, жесты, шаг назад, «убрать всё», подсказки
extension EditorModel {
    func select(_ id: UUID?) {
        if selected != id { withAnimation(.easeOut(duration: 0.15)) { selected = id } }
        keepFrame()
    }

    /// рамка выбранного сама гаснет через 3 секунды без касаний
    func keepFrame() {
        fadeTask?.cancel()
        guard selected != nil else { return }
        fadeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled, let self, !self.box.history.inGesture else { return }
            withAnimation(.easeOut(duration: 0.2)) { self.selected = nil }
        }
    }

    func begin() { if !box.history.inGesture { edit { $0.beginGesture() } }; fadeTask?.cancel() }

    /// пока игрушку несёт палец, наклон телефона её не качает
    func move(_ id: UUID, _ change: (inout DecorItem) -> Void) { Tilt.shared.hold(id); edit { $0.live { $0.update(id, change) } } }

    func end() {
        Tilt.shared.hold(nil)
        guard box.history.inGesture else { return }
        if let id = selected { edit { $0.live { $0.raise(id) } } }
        if edit({ $0.endGesture() }) { changed() } else { keepFrame() }
    }

    func removeSelected() {
        guard let id = selected else { return }
        selected = nil
        var done = false
        withAnimation(.easeOut(duration: 0.18)) { done = edit { $0.apply { $0.remove(id) } } }
        if done { changed() }
    }

    func undo() {
        guard canUndo || box.history.inGesture else { return }
        withAnimation(.easeInOut(duration: 0.2)) { _ = edit { $0.undo() } }
        if let s = selected, !state.items.contains(where: { $0.id == s }), !state.strands.contains(where: { $0.id == s }) { selected = nil }
        changed()
    }

    /// ✕ коснулись коротко: 6 секунд подсказки, ничего не удаляется
    func warnClear() {
        warnTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { warn = true }
        warnTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.3)) { self?.warn = false } }
        }
    }

    /// ✕ удержали до конца
    func clear() {
        selected = nil
        warnTask?.cancel()
        warn = false
        Haptics.ok()
        var done = false
        withAnimation(.easeOut(duration: 0.35)) { done = edit { $0.clear() } }
        if done { changed() }
    }

    func flash(_ text: String) {
        noteTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { note = text }
        noteTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.2)) { self?.note = nil } }
        }
    }
}
