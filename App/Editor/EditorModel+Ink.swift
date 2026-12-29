import SwiftUI

/// Рисовалка: открыть, вести кисть, стирать
extension EditorModel {
    func paint() {
        guard !painting else { closePaint(); return }
        fadeTask?.cancel()
        erasing = false
        withAnimation(.easeOut(duration: 0.3)) { painting = true; selected = nil }
    }

    func closePaint() {
        guard painting else { return }
        inkEnd()
        withAnimation(.easeIn(duration: 0.22)) { painting = false }
        ArtStore.shared.drop("draw/b_")
    }

    func inkBegin(_ p: LinePoint) {
        if erasing { begin(); live.eraserAt = p; erase(p); return }
        guard !Shop.shared.limited || brush.isFree else { onLimit(); return }
        guard state.hasInkRoom() else { Haptics.tap(); flash(L("tree.full")); return }
        // чужой незаконченный жест — отдельный шаг
        end()
        live.raw = [p]; live.clean = 0
        live.scribble = Scribble(brush: brush, color: color, path: LinePath.pack(live.raw), size: brush.isSized ? scale : nil)
    }

    func inkMove(_ p: LinePoint) {
        if let from = live.eraserAt {
            let n = max(1, Int((from.distance(p) / (Eraser.radius * 0.5)).rounded(.up)))
            for i in 1...n { let t = Double(i) / Double(n); erase(LinePoint(x: from.x + (p.x - from.x) * t, y: from.y + (p.y - from.y) * t)) }
            live.eraserAt = p
            return
        }
        guard var s = live.scribble, let last = live.raw.last, last.distance(p) > 0.004 else { return }
        // живая линия рисуется заново на каждое движение: очень длинная делится на куски, чтобы палец не тормозил.
        // Куски ложатся в один открытый жест, шаг «назад» запишет inkEnd. Неон — одна сплошная линия:
        // у него сначала убираются лишние точки, режется он намного реже
        if s.brush == .neon, live.raw.count - live.clean >= Self.inkPart {
            live.raw = LinePath.thinned(live.raw, from: live.clean, eps: Self.inkEps)
            live.clean = live.raw.count - 1
        }
        if live.raw.count >= (s.brush == .neon ? Self.inkPart * 4 : Self.inkPart) {
            inkLay(s)
            // цвет и наклейки продолжаются с конца уложенного куска: длина — той же плавной линии, что на экране
            s.offset += LinePath.length(LinePath.smooth(LinePath.unpack(inkPath), step: 0.006))
            s.id = UUID()
            live.raw = [last]; live.clean = 0
            if !state.hasInkRoom() { inkFull(); return }
        }
        live.raw.append(p)
        // место кончилось посреди линии: нарисованное остаётся
        if !state.hasInkRoom(live: live.raw.count) { inkLay(s); inkFull(); return }
        s.path = LinePath.pack(live.raw)
        live.scribble = s
    }

    func inkEnd() {
        if live.eraserAt != nil {
            live.eraserAt = nil
            if edit({ $0.endGesture() }) { changed() }
            return
        }
        guard let s = live.scribble else { return }
        // сначала линия на ёлке, потом гаснет живая — без мигания
        inkLay(s)
        inkStop()
    }

    private func inkStop() {
        live.raw = []
        live.scribble = nil
        if edit({ $0.endGesture() }) { changed() }
    }

    /// предел рисунка: линия закончена, дальше палец не рисует
    private func inkFull() {
        inkStop()
        Haptics.tap()
        flash(L("tree.full"))
    }

    /// точек в куске живой линии
    private static let inkPart = 250
    private static let inkEps = 0.0015

    /// путь под пальцем без лишних точек
    private var inkPath: [Int] { LinePath.pack(LinePath.simplify(live.raw, eps: Self.inkEps)) }

    /// линия или её кусок — на ёлку, жест остаётся открытым
    private func inkLay(_ s: Scribble) {
        var s = s
        s.path = inkPath
        edit { $0.live { $0.scribbles.append(s) } }
    }

    private func erase(_ p: LinePoint) {
        let left = Eraser.erase(state.scribbles, at: p)
        if left != state.scribbles { edit { $0.live { $0.scribbles = left } } }
    }
}
