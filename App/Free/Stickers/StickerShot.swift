import SwiftUI

/// Большая готовая наклейка: считается одна, последняя выбранная; прежняя отменяется
@MainActor
final class StickerShot: ObservableObject {
    @Published private(set) var image: UIImage?
    private var want: Int?
    private var made: Int?
    private var task: Task<Void, Never>?
    private let lane = StickerLane()

    func render(_ photo: UIImage, _ i: Int) {
        task?.cancel()
        want = i
        let lane = lane
        task = Task { [weak self] in
            let img = await lane.make(photo, GlassFrame.all[i], side: 1600)
            guard !Task.isCancelled, let self, let img else { return }
            self.image = img
            self.made = i
        }
    }

    /// наклейка именно с той рамкой, что выбрана сейчас: если она ещё считается — дождаться
    func ready() async -> UIImage? {
        while let t = task {
            await t.value
            if t == task { break }
        }
        return want != nil && made == want ? image : nil
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func clear() {
        stop()
        image = nil; want = nil; made = nil
    }
}
