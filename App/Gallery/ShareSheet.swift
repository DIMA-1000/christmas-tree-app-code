import UIKit

/// Обычное меню iPhone «Поделиться». Временные копии (ShareFile) убираются, когда меню закрыли и получатель забрал файл
@MainActor
enum ShareSheet {
    private static weak var sheet: UIActivityViewController?

    static var isOpen: Bool { sheet?.presentingViewController != nil }

    /// ретро-снимок в WebP многие приложения не принимают — уходит копия в JPEG (как в Фото, Snapshot.jpeg).
    /// Разбор и сжатие большого снимка — в фоне, экран не замирает; копию ShareFile убирает после отправки.
    /// Ушли со страницы или отменили, пока готовилась копия, — меню не открывается
    static func photo(_ u: URL) async {
        if u.pathExtension == "jpg" { show([u]); return }
        let page = TopController.find()
        guard let copy = await jpeg(u) else { return }
        guard !Task.isCancelled, TopController.stays(page) else { ShareFile.remove(copy); return }
        show([copy])
    }

    /// копия снимка в JPEG (ShareFile) — для меню и для мессенджера (MediaSend); разбор и сжатие в фоне
    static func jpeg(_ u: URL) async -> URL? {
        let name = u.deletingPathExtension().lastPathComponent + ".jpg"
        return await Task.detached(priority: .userInitiated) { () -> URL? in
            autoreleasepool { Snapshot.jpeg(u).flatMap { ShareFile.put($0, name) } }
        }.value
    }

    /// страница ёлки в App Store: ссылка уходит рядом с каждой картинкой и роликом
    static var store: String { AppInfo.store?.absoluteString ?? "" }
    static var message: String { L("share.app") + (store.isEmpty ? "" : "\n" + store) }

    /// картинка или ролик — плюс короткая строка и ссылка на App Store, чтобы друг мог скачать ёлку.
    /// Приглашение в ёлку с друзьями уже несёт свою строку со ссылкой — второй не нужно
    static func show(_ items: [Any]) {
        let items = items.contains { $0 is String } ? items : items + [message]
        let copies = items.compactMap { $0 as? URL }.filter(ShareFile.isCopy)
        guard !isOpen, let top = TopController.find() else { copies.forEach(ShareFile.remove); return }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.excludedActivityTypes = [.assignToContact, .addToReadingList]
        top.present(vc, animated: true)
        sheet = vc
        for u in copies { Task { await ShareFile.removeAfterSending(u) } }
    }
}

@MainActor
enum TopController {
    /// поверх экрана ничего не открыто
    static var isClear: Bool {
        let w = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        guard let root = (w?.windows.first(where: \.isKeyWindow) ?? w?.windows.first)?.rootViewController else { return false }
        return root.presentedViewController == nil
    }

    /// страница, с которой нажали «отправить», всё ещё открыта и ничем не накрыта. Ушли, пока готовилась картинка, — меню не нужно
    static func stays(_ page: UIViewController?) -> Bool { page != nil && find() === page }

    static func find() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let s = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return nil }
        var top = (s.windows.first(where: \.isKeyWindow) ?? s.windows.first)?.rootViewController
        while let p = top?.presentedViewController, !p.isBeingDismissed { top = p }
        return top
    }
}
