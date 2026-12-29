import SwiftUI

/// Ёлка и шаги назад. Меняется на каждое движение пальца, поэтому на неё подписаны только сама ёлка и пунктир выбранного;
/// кнопки, лента и подсказки слушают EditorModel, который меняется редко
@MainActor
final class SceneBox: ObservableObject {
    private(set) var history: EditHistory
    var state: SceneState { history.state }

    init(_ h: EditHistory) { history = h }

    /// изменение на месте, без копии всей истории
    func change<T>(_ f: (inout EditHistory) -> T) -> T {
        objectWillChange.send()
        return f(&history)
    }
}

/// Линия, которую палец ведёт прямо сейчас: гирлянда, мишура, кисть или ластик. Слушает только слой этой линии
@MainActor
final class LiveStroke: ObservableObject {
    @Published var strand: Strand?
    /// у ёлки-фото линия без кусков над шарами и бантом: что видно под пальцем. nil — линия целиком
    @Published var parts: [Strand]?
    @Published var scribble: Scribble?
    @Published var eraserAt: LinePoint?
    var raw: [LinePoint] = []
    var drawn = 0.0
    /// до этой точки raw уже без лишних (рисовалка)
    var clean = 0
}
