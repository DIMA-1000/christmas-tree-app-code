import Foundation

/// Свайп или рисование: короткий резкий прямой бросок листает, а не рисует
enum Flick {
    enum Turn: Equatable { case left, right, up, down }

    static func turn(dx: Double, dy: Double, min limit: Double = 46) -> Turn? {
        if abs(dx) > abs(dy) * 1.15, abs(dx) > limit { return dx < 0 ? .left : .right }
        if abs(dy) > abs(dx) * 1.15, abs(dy) > limit { return dy < 0 ? .up : .down }
        return nil
    }

    /// seconds — сколько длилось касание, drawn — длина пути пальца, straight — расстояние от начала до конца (точки экрана)
    static func isFlick(seconds: Double, drawn: Double, straight: Double) -> Bool { seconds < 0.22 && straight > 70 && straight > drawn * 0.93 }
}
