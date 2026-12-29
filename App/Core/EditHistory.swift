import Foundation

/// Последние 10 шагов назад; старые выпадают, память не растёт. Один жест (перетащил, повернул) = один шаг. Корзина — тоже шаг, её можно вернуть.
/// Шаг хранит только то, чем прежняя ёлка отличалась: при 300 игрушках это одна игрушка, а не копия всей ёлки
struct EditHistory: Codable, Equatable, Sendable {
    private(set) var state: SceneState
    private(set) var past: [SceneStep] = []
    /// состояние до начала жеста
    private var gestureStart: SceneState?
    static let limit = 10

    /// в черновик пишется и сама ёлка, и эти шаги: «назад» работает и после выхода из приложения.
    private enum CodingKeys: String, CodingKey { case state, steps = "past" }

    init(_ state: SceneState) { self.state = state }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        state = try c.decode(SceneState.self, forKey: .state)
        // в черновиках прежних сборок нет ключа past: там другая форма ёлки, места съехали бы — начинаем с чистой
        past = try c.decode([SceneStep].self, forKey: .steps)
        if past.count > Self.limit { past.removeFirst(past.count - Self.limit) }
    }

    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(state, forKey: .state)
        try c.encode(past, forKey: .steps)
    }

    private static func steps(_ all: [SceneState], to last: SceneState) -> [SceneStep] {
        zip(all, all.dropFirst() + [last]).map { SceneStep(back: $1, to: $0) }
    }

    /// предметы, которых больше нет в каталоге, убираются из каждого шага; шаги, ставшие пустыми, выпадают.
    /// f смотрит на каждую вещь отдельно, поэтому сначала проверяются все вещи разом: обычно чистить нечего
    mutating func cleaned(_ f: (SceneState) -> SceneState) {
        endGesture()
        var all = state
        for s in past { s.gather(into: &all) }
        if f(all) == all { return }
        var old: [SceneState] = [], s = state
        for p in past.reversed() { p.undo(&s); old.append(s) }
        state = f(state)
        var out: [SceneState] = []
        for s in old.reversed().map(f) where s != out.last { out.append(s) }
        if out.last == state { out.removeLast() }
        past = Self.steps(out, to: state)
    }

    private mutating func keep(_ s: SceneStep) {
        past.append(s)
        if past.count > Self.limit { past.removeFirst(past.count - Self.limit) }
    }

    var canUndo: Bool { !past.isEmpty }
    var inGesture: Bool { gestureStart != nil }

    /// обычное действие: сразу записывается шагом; пустое изменение шагом не считается
    @discardableResult
    mutating func apply(_ change: (inout SceneState) -> Void) -> Bool {
        endGesture()
        var next = state
        change(&next)
        guard next != state else { return false }
        keep(SceneStep(back: next, to: state))
        state = next
        return true
    }

    mutating func beginGesture() { if gestureStart == nil { gestureStart = state } }

    /// движение пальца: картинка меняется, шаг запишется в конце жеста
    mutating func live(_ change: (inout SceneState) -> Void) {
        beginGesture()
        change(&state)
    }

    @discardableResult
    mutating func endGesture() -> Bool {
        guard let start = gestureStart else { return false }
        gestureStart = nil
        guard start != state else { return false }
        keep(SceneStep(back: state, to: start))
        return true
    }

    @discardableResult
    mutating func undo() -> Bool {
        endGesture()
        guard let last = past.popLast() else { return false }
        last.undo(&state)
        return true
    }

    /// корзина: украшения убраны, выбранная ёлка остаётся
    @discardableResult
    mutating func clear() -> Bool { apply { $0 = $0.bare } }
}

/// Один шаг назад: какие вещи убрать и какие вернуть на прежние места
struct SceneStep: Codable, Equatable, Sendable {
    /// правка одного списка. Номера cut — в нынешнем списке, at — в прежнем, оба по возрастанию
    struct Patch<T: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
        var cut: [Int] = []
        var at: [Int] = []
        var put: [T] = []

        init?(back new: [T], to old: [T]) {
            var i = 0, j = 0, a = old.count, b = new.count
            while i < a, j < b, old[i] == new[j] { i += 1; j += 1 }
            while a > i, b > j, old[a - 1] == new[b - 1] { a -= 1; b -= 1 }
            if i == a, j == b { return nil }
            while i < a || j < b {
                if i < a, j < b, old[i] == new[j] { i += 1; j += 1; continue }
                // вещь подняли наверх: из середины она ушла, остальные на месте
                let gone = j < b && i + 1 < a && old[i + 1] == new[j], extra = i < a && j + 1 < b && new[j + 1] == old[i]
                if i < a, gone || !extra { at.append(i); put.append(old[i]); i += 1 }
                if j < b, !gone { cut.append(j); j += 1 }
            }
        }

        func undo(_ list: inout [T]) {
            var out: [T] = []
            out.reserveCapacity(list.count + put.count)
            var c = 0, p = 0
            for (n, v) in list.enumerated() {
                if c < cut.count, cut[c] == n { c += 1; continue }
                while p < at.count, p < put.count, at[p] <= out.count { out.append(put[p]); p += 1 }
                out.append(v)
            }
            if p < put.count { out += put[p...] }
            list = out
        }
    }

    private var tree: String?
    private var items: Patch<DecorItem>?
    private var strands: Patch<Strand>?
    private var scribbles: Patch<Scribble>?

    init(back new: SceneState, to old: SceneState) {
        tree = old.tree == new.tree ? nil : old.tree
        items = Patch(back: new.items, to: old.items)
        strands = Patch(back: new.strands, to: old.strands)
        scribbles = Patch(back: new.scribbles, to: old.scribbles)
    }

    func undo(_ s: inout SceneState) {
        if let tree { s.tree = tree }
        items?.undo(&s.items)
        strands?.undo(&s.strands)
        scribbles?.undo(&s.scribbles)
    }

    /// все вещи этого шага — в общую кучу для проверки каталогом
    func gather(into s: inout SceneState) {
        s.items += items?.put ?? []
        s.strands += strands?.put ?? []
        s.scribbles += scribbles?.put ?? []
    }
}
