import SwiftUI

/// Затвор (показ ёлки) и сохранение в галерею приложения
extension EditorModel {
    /// 3, 2, 1 — и на экране только ёлка, крупно на чёрном: гирлянды мигают, идёт снег. Через 20 секунд или вторым касанием всё возвращается
    func light() {
        if lit { stopShow(); return }
        guard count == nil else { return }
        closePaint()
        end()
        selected = nil
        Haptics.shot()
        showTask = Task { [weak self] in
            for n in [3, 2, 1] {
                guard let self, !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.18)) { self.count = n }
                Haptics.click()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            guard let self, !Task.isCancelled else { return }
            Haptics.ok()
            withAnimation(.easeInOut(duration: 0.55)) { self.count = nil; self.lit = true }
            self.runShow()
        }
    }

    /// показ идёт ещё 20 секунд и гаснет сам
    func runShow() {
        // показ закрыли, пока снимок сохранялся, и затвор уже нажат снова — отсчёт не трогаем
        guard lit else { return }
        showTask?.cancel()
        showTask = Task { [weak self] in
            for _ in 0..<Self.showTime {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                // поверх показа открыто окно — время стоит
                while !Task.isCancelled, !TopController.isClear { try? await Task.sleep(nanoseconds: 300_000_000) }
                if Task.isCancelled { return }
            }
            self?.stopShow()
        }
    }

    /// человек сохраняет или отправляет — показ ждёт
    func holdShow() { showTask?.cancel() }

    func stopShow() {
        showTask?.cancel()
        withAnimation(.easeInOut(duration: 0.45)) { lit = false; count = nil }
        ArtStore.shared.drop("snow/"); ArtStore.shared.drop("show/")
    }

    /// ёлка без кнопок — картинкой в галерею приложения, без звука
    func save(_ then: @escaping (UIImage) -> Void) {
        guard !saving else { return }
        end()
        saving = true
        selected = nil
        shotTask = Task {
            let img = await Snapshot.render(state, catalog)
            // пока рисовали, нажали «удалить все данные»
            if Task.isCancelled { return }
            saving = false
            if let img { Haptics.ok(); then(img) } else { flash(L("shot.failed")) }
        }
    }
}
