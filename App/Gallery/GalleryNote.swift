import SwiftUI

/// Короткая надпись внизу («Сохранено», «нет места»): сама гаснет
@MainActor
final class GalleryNote: ObservableObject {
    @Published private(set) var text: String?
    private var task: Task<Void, Never>?

    func say(_ t: String, for seconds: Double = 2.4) {
        task?.cancel()
        withAnimation { text = t }
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { withAnimation { self?.text = nil } }
        }
    }
}

/// Плашка с надписью: за ней следит только она сама
struct NotePlate: View {
    @ObservedObject var note: GalleryNote
    var body: some View {
        if let t = note.text { Plate(text: t) }
    }
}
