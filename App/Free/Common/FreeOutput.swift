import SwiftUI

/// Готовая картинка: сохранить или отправить. Прозрачная наклейка остаётся PNG
@MainActor
final class FreeOutput: ObservableObject {
    @Published private(set) var note: String?
    private var task: Task<Void, Never>?
    /// уже сохраняется: второе быстрое нажатие не делает копию
    private var saving = false
    private var sending: Task<Void, Never>?

    func save(_ i: UIImage, png: Bool = false) { if saving { return }; Task { await save(data: Self.pack(i, png: png)) } }
    /// page — страница в момент нажатия (TopController.find): ушли с неё — меню уже не откроется
    func send(_ i: UIImage, png: Bool = false, from page: UIViewController?) {
        sending?.cancel()
        sending = Task { await send(data: Self.pack(i, png: png), png: png, from: page) }
    }
    /// вернулись к началу той же страницы
    func cancelSend() { sending?.cancel() }

    func save(data: Data?) async {
        guard !saving else { return }
        guard let data else { say(L("no.space")); return }
        saving = true
        defer { saving = false }
        let r = await Snapshot.save(data: data)
        if r == .saved { Haptics.ok() }
        say(L(r == .saved ? "saved" : (r == .noAccess ? "no.access" : "no.space")))
    }

    func send(data: Data?, png: Bool = false, from page: UIViewController?) async {
        guard let data, let file = await ShareFile.write(data, png ? "sticker.png" : "photo.jpg") else { say(L("no.space")); return }
        guard !Task.isCancelled, TopController.stays(page) else { ShareFile.remove(file); return }
        ShareSheet.show([file])
    }

    func say(_ t: String) {
        task?.cancel()
        withAnimation { note = t }
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if !Task.isCancelled { withAnimation { self?.note = nil } }
        }
    }

    private static func pack(_ i: UIImage, png: Bool) async -> Data? {
        await Task.detached(priority: .userInitiated) { autoreleasepool { png ? i.pngData() : i.jpegData(compressionQuality: 0.95) } }.value
    }
}

/// Плашка страницы. Подписана на неё только она сама: появилось «Сохранено» — страница не перестраивается
struct FreeNote: View {
    @ObservedObject var out: FreeOutput
    var body: some View { if let n = out.note { Plate(text: n) } }
}
