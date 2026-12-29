import SwiftUI
import PhotosUI

/// Как снимки попадают в галерею: камера или выбранные фото — по одному, чтобы в памяти было не больше одного
@MainActor
final class GalleryIntake: ObservableObject {
    @Published var picking = false
    @Published var shooting = false
    @Published var items: [PhotosPickerItem] = []
    @Published private(set) var loading = false
    let note = GalleryNote()
    /// галерея на экране; закрыли — камера и звук успеха уже не нужны
    var shown = true
    private let store: GalleryStore
    private var queue: [PhotosPickerItem] = []
    private var work: Task<Void, Never>?

    init(_ store: GalleryStore) { self.store = store }

    func shoot() {
        Task {
            let ok = await CameraPage.allowed()
            guard shown else { return }
            if ok { shooting = true } else { note.say(L("no.camera")) }
        }
    }

    /// снимок камеры: сохраняется, даже если галерею сразу закрыли
    func keep(_ img: UIImage) {
        let begun = store.round
        Task { if await store.add(img, photo: true, since: begun) { Haptics.ok() } else { note.say(L("no.space")) } }
    }

    /// выбранные фото; первое выбранное окажется первым. Выбрали ещё, пока грузится, — встанут в ту же очередь
    func load(_ v: [PhotosPickerItem]) {
        queue += v.reversed()
        guard work == nil else { return }
        loading = true
        let begun = store.round
        work = Task {
            await run(begun)
            loading = false
            work = nil
        }
    }

    private func run(_ begun: Int) async {
        var added = 0
        while !queue.isEmpty {
            let i = queue.removeFirst()
            let d = try? await i.loadTransferable(type: Data.self)
            // пока фото грузилось, нажали «удалить все данные»
            guard store.round == begun else { queue = []; return }
            guard let d else { note.say(L("shot.failed")); continue }
            switch await store.add(data: d, since: begun) {
            case .done: added += 1
            case .unreadable: note.say(L("shot.failed"))
            case .wiped: queue = []; return
            case .noSpace:
                queue = []
                note.say(L("no.space"))
                return
            }
        }
        if added > 0, shown { Haptics.ok() }
    }
}

/// Поверх полок: кружок загрузки, надпись, выбор фото и камера
struct IntakeLayer: View {
    @ObservedObject var intake: GalleryIntake

    var body: some View {
        Color.clear.allowsHitTesting(false)
            .overlay { if intake.loading { ProgressView().controlSize(.large).tint(.white).padding(22).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).environment(\.colorScheme, .dark) } }
            .overlay(alignment: .bottom) { NotePlate(note: intake.note).padding(.bottom, 24) }
            .photosPicker(isPresented: $intake.picking, selection: $intake.items, maxSelectionCount: 12, matching: .images)
            .onChange(of: intake.items) { _, v in if !v.isEmpty { intake.items = []; intake.load(v) } }
            .fullScreenCover(isPresented: $intake.shooting) {
                CameraPage { img in
                    intake.shooting = false
                    if let img { intake.keep(img) }
                }
                .ignoresSafeArea()
            }
    }
}
