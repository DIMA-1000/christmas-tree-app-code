import UIKit
import MessageUI

/// 24.12 (владелец): готовая картинка ёлки или ролик — в мессенджер, выбранный в шторке значков (ChatKey → InviteSheet).
/// Без чужого SDK iPhone отдаёт файл прямо в приложение только так: WhatsApp — его собственные файлы .wai/.wam (меню «открыть в»
/// показывает один WhatsApp), Сообщения — окно сообщения уже с файлом. LINE, KakaoTalk, Instagram, TikTok, Facebook берут картинку
/// и ролик только из меню iPhone «Поделиться» (их значки там в первом ряду) — оно и открывается; мессенджера нет на телефоне — тоже оно.
/// file — временная копия (ShareFile): её убирает меню или следующий запуск
@MainActor
enum MediaSend {
    /// меню «открыть в WhatsApp» живёт, пока открыто
    private static var door: UIDocumentInteractionController?
    private static let done = MessageDone()

    /// шторка значков закрывается: подождать, пока сверху снова страница под ней (не дольше 1,5 с), — иначе новое окно не откроется
    static func settle(_ page: UIViewController?) async {
        for _ in 0..<15 where TopController.find() !== page { try? await Task.sleep(nanoseconds: 100_000_000) }
    }

    static func send(_ id: String, file: URL, video: Bool) async {
        guard InviteSend.installed(id) else { ShareSheet.show([file]); return }
        switch id {
        case "whatsapp": if await whatsapp(file, video: video) { return }
        case "messages": if messages(file) { return }
        default: break
        }
        ShareSheet.show([file])
    }

    /// WhatsApp: копия с его расширением, меню «открыть в» только с WhatsApp
    private static func whatsapp(_ file: URL, video: Bool) async -> Bool {
        let name = "tree." + (video ? "wam" : "wai")
        let copy = await Task.detached(priority: .userInitiated) { () -> URL? in
            guard let dest = ShareFile.put(Data(), name) else { return nil }
            let fm = FileManager.default
            try? fm.removeItem(at: dest)
            if (try? fm.linkItem(at: file, to: dest)) != nil || (try? fm.copyItem(at: file, to: dest)) != nil { return dest }
            ShareFile.remove(dest)
            return nil
        }.value
        guard let copy, let top = TopController.find(), let view = top.view else { return false }
        let d = UIDocumentInteractionController(url: copy)
        d.uti = video ? "net.whatsapp.movie" : "net.whatsapp.image"
        let at = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 60, width: 1, height: 1)
        guard d.presentOpenInMenu(from: at, in: view, animated: true) else { ShareFile.remove(copy); return false }
        door = d
        return true
    }

    /// Сообщения: окно сообщения с файлом и строкой со ссылкой на App Store
    private static func messages(_ file: URL) -> Bool {
        guard MFMessageComposeViewController.canSendText(), MFMessageComposeViewController.canSendAttachments(), let top = TopController.find() else { return false }
        let c = MFMessageComposeViewController()
        c.messageComposeDelegate = done
        c.body = ShareSheet.message
        guard c.addAttachmentURL(file, withAlternateFilename: nil) else { return false }
        top.present(c, animated: true)
        return true
    }
}

/// окно сообщения закрывается само после отправки или отмены
private final class MessageDone: NSObject, MFMessageComposeViewControllerDelegate {
    func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
        // окно iPhone зовёт это на главном потоке
        MainActor.assumeIsolated { controller.dismiss(animated: true) }
    }
}
