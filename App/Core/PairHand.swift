import Foundation

/// Пара «в руке» (одиночный режим): какая половинка повиснет следующей.
/// Владелец 24.12: «красное нанёс, вторым не туда попал — попытка пропала». Теперь промах ничего не тратит:
/// половинка остаётся в руке до успешной постановки; касание уже повешенной половинки в руке её не сбрасывает;
/// обе висят — в руке снова первая (рука не пустеет, человек не застревает).
/// 2 промаха подряд — маленькая стрелка к паре вверху справа (EditorModel.pointPair). Проверка: Tests/PairHandChecks.swift
struct PairHand: Equatable {
    /// какая половинка повиснет следующей
    private(set) var part = 0
    /// уже повешенные половинки этой пары
    private(set) var hung: Set<Int> = []
    /// касаний подряд, после которых ничего не повисло
    private(set) var misses = 0
    /// после стольких промахов подряд — стрелка к паре
    static let pointAfter = 2

    /// выбрали заново (другая карточка, другой столбик): сначала первая половинка
    mutating func arm() { self = PairHand() }

    /// коснулись половинки в руке — она повиснет следующей; повешенные не забываются
    mutating func choose(_ half: Int) { part = max(0, half) }

    /// половинка повисла. count — сколько их у пары. Следующая — ещё не висевшая; висят все — снова первая
    mutating func placed(of count: Int) {
        misses = 0
        hung.insert(part)
        if let next = (0..<max(1, count)).first(where: { !hung.contains($0) }) { part = next } else { hung = []; part = 0 }
    }

    /// касание ничего не повесило: половинка та же. true — пора показать стрелку
    @discardableResult mutating func missed() -> Bool {
        misses += 1
        return misses >= Self.pointAfter
    }

    /// половинку взяли пальцем из руки (она уже на ёлке под пальцем): что было до — вернуть, если её не примут
    mutating func lift(_ half: Int, of count: Int) -> PairHand {
        choose(half)
        let before = self
        placed(of: count)
        return before
    }

    /// взятую пальцем не приняли (занято, под кнопками) или вернули в руку — в руке снова она, ничего не потрачено
    mutating func drop(back before: PairHand) { self = before }
}
