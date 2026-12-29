import SwiftUI
import Photos

/// Ролик финала: собирается заранее в фоне, пока смотрят готовую ёлку. «Отправить» и «Сохранить» берут готовый файл;
/// нажали раньше — ждут его. Экран закрыли — сборка остановлена, файл удалён
@MainActor
final class FriendsFilm: ObservableObject {
    /// р10: сколько собрано — на экран идёт, только когда ролик ждут (hurry); пока собирается тихо в фоне, финал (ёлка, снег, салют)
    /// не перерисовывается каждые несколько кадров ролика
    @Published private(set) var progress = 0.0
    @Published private(set) var url: URL?
    @Published private(set) var failed = false
    /// р10: из чего собран ролик (ёлка, снег, фон, все вещи, участники, сроки): поздно пришли вещи — другой ролик, тот же — не собирать
    private var built: FilmKey?
    private var raw = 0.0
    private var watched = false
    private var job: Task<Void, Never>?
    /// р8: приоритет идущей сборки — низкий, пока ролик никто не ждёт; ждут — hurry() поднимает его у той же сборки
    private var pace: FriendsFilmWriter.Pace?
    /// номер сборки: ответ старой сборки не трогает новую
    private var runs = 0

    var making: Bool { job != nil }

    /// собрать ролик этой ёлки с этим снегом, если ещё не собран и не собирается.
    /// 23.12 (владелец): снег для ролика выбирают слева в финале — другой снег, другой ролик; nil — снег создателя ёлки
    func prepare(_ s: FriendsState, catalog: Catalog, snow pick: String? = nil) {
        let want = pick ?? (s.look?.scene ?? SceneLook.mine).snow
        let key = FilmKey(s, snow: want)
        if built != key { drop() }
        guard job == nil, url == nil else { return }
        built = key
        failed = false
        progress = 0
        raw = 0
        watched = false
        let plan = Self.plan(s, catalog: catalog, snow: want)
        runs += 1
        let run = runs, speed = FriendsFilmWriter.Pace()
        pace = speed
        job = Task(priority: .utility) { [weak self] in
            let made = try? await FriendsFilmWriter.make(plan, pace: speed) { p in
                guard let self, self.runs == run else { return }
                self.raw = p
                if self.watched { self.progress = p }
            }
            // пока собирался, экран закрыли или ёлку сменили — файл не нужен
            guard let self, self.runs == run else { if let made { ShareFile.remove(made) }; return }
            self.job = nil
            self.pace = nil
            if let made, !Task.isCancelled {
                self.url = made
                Task.detached(priority: .utility) { Self.keep(made) }
            } else {
                if let made { ShareFile.remove(made) }
                self.failed = true
            }
        }
    }

    /// всё, что нужно ролику, — сейчас, на главном потоке
    static func plan(_ s: FriendsState, catalog: Catalog, snow: String? = nil) -> FriendsFilmPlan {
        var emblems: [Int: String] = [:]
        for m in s.members { emblems[m.no] = m.emblem }
        // 23.12 (владелец): в ролике — фон и снег создателя ёлки; сервер ещё не знает — мои
        let look = s.look?.scene ?? SceneLook.mine
        return FriendsFilmPlan(tree: s.tree, list: FriendsReel.order(s.placements), catalog: catalog, emblems: emblems,
                               seats: s.members.map(\.no).sorted(), seconds: FriendsEpisodes.seconds(endsAt: s.endsAt, finishedAt: s.finishedAt),
                               back: look.backPath, snow: snow ?? look.snow, end: L("share.event"), app: L("app.full"),
                               store: ShareSheet.store, name: AppName.shown)
    }

    // MARK: последний ролик

    /// 22.12 (владелец): последний ролик «С друзьями» остаётся в телефоне — ретро-квест отправляет его
    /// (YouTube Shorts берёт только видео). Новый ролик заменяет старый; в резервную копию iCloud не идёт
    nonisolated static var lastURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("friends", isDirectory: true)
        return dir.appendingPathComponent("last.mp4")
    }

    /// последний ролик, если он есть
    nonisolated static var last: URL? { FileManager.default.fileExists(atPath: lastURL.path) ? lastURL : nil }

    /// копия готового ролика на место прежнего; вызывать в фоне
    nonisolated private static func keep(_ made: URL) {
        let fm = FileManager.default, dest = lastURL, dir = dest.deletingLastPathComponent(), tmp = dir.appendingPathComponent("next.mp4")
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            var v = URLResourceValues()
            v.isExcludedFromBackup = true
            var d = dir
            try? d.setResourceValues(v)
            try? fm.removeItem(at: tmp)
            try fm.copyItem(at: made, to: tmp)
            try? fm.removeItem(at: dest)
            try fm.moveItem(at: tmp, to: dest)
        } catch { try? fm.removeItem(at: tmp) }
    }

    /// р8: ролик ждут («Поделиться», «Сохранить», мессенджер нажали раньше, чем готов) — та же сборка дальше с высоким приоритетом, вторая не начинается
    func hurry() {
        guard job != nil else { return }
        watched = true
        progress = raw
        pace?.hurry()
    }

    /// остановить сборку и удалить файл
    func drop() {
        runs += 1
        job?.cancel()
        job = nil
        pace = nil
        built = nil
        if let url { ShareFile.remove(url) }
        url = nil
        progress = 0
        raw = 0
        watched = false
        failed = false
    }

    /// копия для меню «Отправить»: меню её само удалит, а ролик остаётся для «Сохранить» и новой отправки
    func copy() async -> URL? {
        guard let url else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> URL? in
            guard let dest = ShareFile.put(Data(), url.lastPathComponent) else { return nil }
            let fm = FileManager.default
            try? fm.removeItem(at: dest)
            // жёсткая ссылка: место не тратится; не вышло — обычная копия
            if (try? fm.linkItem(at: url, to: dest)) != nil || (try? fm.copyItem(at: url, to: dest)) != nil { return dest }
            ShareFile.remove(dest)
            return nil
        }.value
    }

    /// в Фото телефона: только право добавлять
    func save() async -> Snapshot.SaveResult {
        guard let url else { return .failed }
        guard await Snapshot.allowed() else { return .noAccess }
        do {
            try await PHPhotoLibrary.shared().performChanges { _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url) }
            return .saved
        } catch { return .failed }
    }
}

