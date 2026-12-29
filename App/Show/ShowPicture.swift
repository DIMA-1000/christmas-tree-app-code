import SwiftUI

/// Картинка показа одиночной ёлки (р8, владелец 24.12: «Сохранить» и «Поделиться» ждали картинку): рисуется в фоне сразу при открытии
/// показа и лежит готовым файлом. «Сохранить», «Поделиться», мессенджер берут её копию — мгновенно; нажали раньше, чем готово, —
/// ждут ту же работу (её приоритет поднимается), вторая не начинается. Другой фон, снег или ёлка — прежняя картинка стирается, рисуется новая.
/// Показ закрыли — работа остановлена, файл удалён
@MainActor
final class ShowPicture: ObservableObject {
    /// всё, от чего зависит картинка
    struct Key: Equatable {
        let state: SceneState
        let back: String?
        let snow: SnowKind?
        let mark: String
    }

    /// картинка готова (кнопки без ожидания)
    @Published private(set) var ready = false
    private var key: Key?
    private var job: Task<URL?, Never>?
    /// готовый файл (удаляется при drop)
    private var file: URL?
    /// номер работы: ответ старой работы не трогает новую
    private var runs = 0

    /// картинка для показа сейчас
    static func key(_ model: EditorModel, back: ShowBack) -> Key {
        Key(state: model.state, back: ShowBack.path(back.shown), snow: SnowChoice.shared.kind, mark: L("app.full"))
    }

    /// нарисовать картинку с этим ключом, если она ещё не нарисована и не рисуется
    @discardableResult
    func prepare(_ k: Key, catalog: Catalog) -> Task<URL?, Never> {
        if let job, key == k { return job }
        drop()
        key = k
        runs += 1
        let run = runs
        // низкий приоритет: показ идёт плавно; ждут картинку — ожидание (await job.value) само поднимает приоритет этой же работы
        let t = Task.detached(priority: .utility) { [weak self] () -> URL? in
            let u = Snapshot.showFile(k.state, catalog, back: k.back, snow: k.snow, mark: k.mark)
            // пока рисовалась, показ закрыли или сменили фон/снег — файл не нужен
            guard let self, await self.done(run, u) else { if let u { ShareFile.remove(u) }; return nil }
            return u
        }
        job = t
        return t
    }

    /// работа run дорисовала: файл ещё нужен — запомнить
    private func done(_ run: Int, _ u: URL?) -> Bool {
        guard runs == run else { return false }
        file = u
        ready = u != nil
        // не вышло — следующее нажатие пробует заново
        if u == nil { key = nil; job = nil }
        return true
    }

    /// копия готовой картинки для одной отправки (её удалит получатель: меню, мессенджер, «Сохранить»); не готова — ждать ту же работу
    func copy(_ k: Key, catalog: Catalog) async -> URL? {
        let t = prepare(k, catalog: catalog), run = runs
        guard let u = await t.value, runs == run else { return nil }
        return await Self.twin(u)
    }

    /// остановить работу и удалить файл
    func drop() {
        runs += 1
        key = nil
        ready = false
        if let file { ShareFile.remove(file) }
        file = nil
        // работа ещё рисует (рисование не прерывается) — её файл удалит она сама: номер уже другой
        job?.cancel()
        job = nil
    }

    /// жёсткая ссылка на файл в своей временной папке: место не тратится; не вышло — обычная копия
    nonisolated private static func twin(_ u: URL) async -> URL? {
        await Task.detached(priority: .userInitiated) { () -> URL? in
            guard let dest = ShareFile.put(Data(), u.lastPathComponent) else { return nil }
            let fm = FileManager.default
            try? fm.removeItem(at: dest)
            if (try? fm.linkItem(at: u, to: dest)) != nil || (try? fm.copyItem(at: u, to: dest)) != nil { return dest }
            ShareFile.remove(dest)
            return nil
        }.value
    }
}
