import SwiftUI

/// Карусель рамок: выбранная рамка и маленькие наклейки. Делаются только ближние к выбранной, от неё в обе стороны;
/// крутят дальше — доделываются следующие
@MainActor
final class StickerThumbs: ObservableObject {
    @Published private(set) var sel = 0
    @Published private(set) var images: [Int: UIImage] = [:]
    private var tried: Set<Int> = []
    private var photo: UIImage?
    private var task: Task<Void, Never>?
    private let lane = StickerLane()
    /// на экране видно по три с каждой стороны, остальное — запас на прокрутку
    private static let reach = 8

    func start(_ small: UIImage?) {
        clear()
        photo = small
        make()
    }

    func choose(_ i: Int) {
        sel = i
        make()
    }

    /// страница уходит — работа останавливается, готовое остаётся
    func pause() {
        task?.cancel()
        task = nil
    }

    func clear() {
        pause()
        photo = nil; sel = 0; images = [:]; tried = []
    }

    private func make() {
        guard task == nil, let photo else { return }
        let lane = lane
        task = Task(priority: .utility) { [weak self] in
            while let i = self?.next() {
                let t = await lane.make(photo, GlassFrame.all[i], side: 200)
                guard !Task.isCancelled, let self else { return }
                self.tried.insert(i)
                if let t { self.images[i] = t }
            }
            if !Task.isCancelled { self?.task = nil }
        }
    }

    /// ближайшая к выбранной рамка, которой ещё нет
    private func next() -> Int? {
        for d in 0...Self.reach {
            for s in [d, -d] {
                let i = LoopMath.wrap(sel + s, GlassFrame.all.count)
                if !tried.contains(i) { return i }
            }
        }
        return nil
    }
}
