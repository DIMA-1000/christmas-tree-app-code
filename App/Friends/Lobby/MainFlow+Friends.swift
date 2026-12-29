import SwiftUI

/// Ёлка с друзьями на главном экране: шторка, полный экран украшения, ссылки
extension MainFlow {
    private var store: FriendsStore { .shared }

    /// «‹» и свайп от левого края на ёлке: назад к вопросу «Как будем украшать ёлку?»
    func toStart() {
        stopAuto()
        guard !finger, !model.isDrawing else { return }
        pages.start = true
    }

    /// «Самостоятельно украсить ёлку»
    func fromStart() {
        pages.start = false
        wake.touch()
    }

    /// кнопка «С друзьями» и «Вернуться в ёлку»: нет ёлки — шторка создания; идёт — комната или украшение
    func openFriends() {
        stopAuto()
        if let p = store.state?.phase, p != .lobby { openPlay() } else { openLobby() }
    }

    /// шторка снизу. Открыто другое окно — сначала оно закрывается
    func openLobby() {
        guard !pages.friends else { return }
        clearPages {
            self.pages.under = UnderSheet.take()
            self.pages.friends = true
        }
    }

    /// украшение и финал во весь экран. Меню «Отправить» не прерываем: ждём, пока его закроют
    func openPlay() {
        guard !pages.play else { return }
        clearPages {
            guard self.store.state != nil else { return }
            self.store.seeFinal()
            self.pages.play = true
        }
    }

    func closePlay() {
        pages.play = false
        wake.touch()
    }

    /// «Новая ёлка» в финале (зелёная круговая стрелка): готовая ёлка уже закрыта (FriendsStore.again), полный экран уходит — главный экран.
    /// р7 (владелец, сборка 50): раньше поверх уходящего полного экрана сразу открывалась шторка создания; теперь только главный экран,
    /// новую ёлку создают его кнопкой «С друзьями». Начатое открытие другого окна отменяется — ничего не выезжает следом
    func newFriendsTree() {
        pages.opening?.cancel()
        pages.opening = nil
        if pages.friends { pages.friends = false }
        if pages.play { pages.play = false }
        // проверяющий р7: «главный экран» = первый экран с блоками «Украшаем с друзьями» / «Украшаю сам», откуда бы ни пришли
        if !pages.start { pages.start = true }
        wake.touch()
    }

    /// ссылка или QR: код → сразу в ёлку. Уже идёт другая — сначала вопрос
    func link(_ code: String) {
        if let l = pages.linked, l.code == code, Date().timeIntervalSince(l.at) < 3 { return }
        pages.linked = (code, Date())
        Task {
            if store.joined, store.state == nil { await store.refresh() }
            if let s = store.state, s.phase != .finished {
                if s.code == code { openFriends(); return }
                pages.swap = code
                if !pages.play { openLobby() }
                return
            }
            // готовая ёлка уступает место новой
            if store.state?.phase == .finished { store.close() }
            pages.link = code
            openLobby()
        }
    }

    /// ответили «да» на вопрос о другой ёлке
    func swapTree(_ code: String) {
        pages.swap = nil
        Task {
            await store.leave()
            pages.link = code
            openLobby()
        }
    }

    /// закрыть все окна поверх ёлки и, когда они ушли, открыть своё
    private func clearPages(then open: @escaping () -> Void) {
        rest()
        pages.opening?.cancel()
        pages.opening = Task {
            // отправку не обрываем
            while ShareSheet.isOpen { try? await Task.sleep(nanoseconds: 300_000_000); if Task.isCancelled { return } }
            if pages.sheet != nil { pages.sheet = nil }
            if pages.gallery { pages.gallery = false }
            if pages.free { pages.free = false }
            pages.toFree = false
            if pages.play { pages.play = false }
            if pages.friends { pages.friends = false }
            for _ in 0..<40 where !TopController.isClear {
                try? await Task.sleep(nanoseconds: 100_000_000)
                if Task.isCancelled { return }
            }
            open()
        }
    }
}
