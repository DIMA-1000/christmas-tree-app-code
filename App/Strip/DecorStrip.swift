import SwiftUI

/// Лента справа — движение ленты Тихой камеры: палец ведёт сразу, бросок — на одну карточку, касание карточки ставит её в рамку.
/// Над карточками и под ними — птички, сами по себе, без подложки; выбранная — та, что в рамке
struct DecorStrip: View, Equatable {
    /// чья лента: сменилась — встаёт на свою карточку без движения
    let key: String
    let kind: DecorKind
    let set: String
    let cards: [Catalog.Entry]
    let focused: String?
    let card: CGFloat
    let gap: CGFloat
    let visible: Int
    /// номер места с рамкой сверху
    let row: Int
    let auto: Bool
    let lang: String
    let focus: (String) -> Void
    /// коснулись карточки, которая уже в рамке
    let tapped: (Catalog.Entry) -> Void
    let touched: () -> Void
    /// картинки не украшений, а из этой папки (фоны показа)
    var folder: String?
    /// шаг «Auto» в секундах
    var pace = 0.8
    /// полоса птички сверху и снизу
    var peek: CGFloat = 0
    /// палец убран с ленты
    var released: () -> Void = {}
    /// толщина розовой рамки: «С друзьями» вдвое толще (р7, п.9 — ControlsRailLayout.ring); рамка той же величины, толще внутрь и наружу
    var ring: CGFloat = 3

    static func == (a: DecorStrip, b: DecorStrip) -> Bool { a.key == b.key && a.cards == b.cards && a.card == b.card && a.peek == b.peek && a.auto == b.auto && a.lang == b.lang }

    /// без подписки: каждый кадр движется только StripTrack
    @State private var motion = LoopMotion()
    @GestureState private var holding = false
    @Environment(\.displayScale) private var scale
    @State private var base: Double?
    /// куда лента ехала, когда её коснулись: частые касания птички не теряются
    @State private var goal = 0.0
    /// карточка в рамке, когда палец коснулся ленты
    @State private var startCard = 0.0
    @State private var dragged = false
    @State private var caught = false
    /// лента уже встала на карточку этого столбика
    @State private var ready = ""

    private var pitch: Double { Double(card + gap) }

    var body: some View {
        GeometryReader { geo in
            let n = cards.count
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle())
                if n > 0 {
                    StripTrack(motion: motion, cards: cards, kind: kind, set: set, card: card, gap: gap, visible: visible, row: row, peek: peek, width: geo.size.width, lang: lang, folder: folder,
                               centered: { centered($0) }, tapped: tapped)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                        .mask { StripPane(peek: peek) }
                }
                if peek > 0, n > 1 {
                    bird("chevron.compact.up").position(x: geo.size.width / 2, y: peek / 2)
                    bird("chevron.compact.down").position(x: geo.size.width / 2, y: geo.size.height - peek / 2)
                }
                // рамка стоит на месте, карточки едут под ней
                RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.pink, lineWidth: ring)
                    .shadow(color: Theme.pink.opacity(0.45), radius: 4)
                    // толстая рамка (6) не выходит за окно столбика: иначе её край и тень обрезаются по бокам
                    .frame(width: min(card + 3, geo.size.width - ring), height: min(card + 3, geo.size.width - ring))
                    .position(x: geo.size.width / 2, y: peek + CGFloat(Double(row) * pitch) + card / 2)
                    .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipShape(StripWindow())
            .contentShape(Rectangle())
            .gesture(drag(count: n, height: geo.size.height))
        }
        .onAppear { reveal() }
        .onChange(of: key) { _, _ in reveal() }
        .onChange(of: holding) { _, h in if !h { settle() } }
        .task(id: auto) {
            // «Auto» листает само, по одной карточке
            var wait = 0.25
            while auto, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                wait = pace
                if Task.isCancelled { return }
                if base == nil { motion.glide(to: motion.pos.rounded() + 1) }
            }
        }
        // все картинки столбика — заранее, начиная с ближних к рамке
        .task(id: "\(key)|\(card)|\(scale)") { await warm() }
        .onDisappear { motion.stop() }
        .accessibilityElement(children: .contain)
    }

    private func bird(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 19, weight: .semibold)).foregroundStyle(.white.opacity(0.75))
            .shadow(color: .black.opacity(0.55), radius: 1)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func warm() async {
        let n = cards.count, side = ArtStore.step(card * scale), mid = cards.firstIndex { $0.id == focused } ?? 0
        let near = (0..<n).sorted { a, b in min(LoopMath.wrap(a - mid, n), LoopMath.wrap(mid - a, n)) < min(LoopMath.wrap(b - mid, n), LoopMath.wrap(mid - b, n)) }
        for i in near {
            if Task.isCancelled { return }
            guard let p = StripCard.art(StripCard.path(cards[i].id, kind: kind, set: set, folder: folder)) else { continue }
            _ = await ArtLane.strip.load(p, side: side)
        }
    }

    private func drag(count n: Int, height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($holding) { _, s, _ in s = true }
            .onChanged { v in
                if base == nil {
                    caught = motion.moving
                    goal = motion.goal
                    motion.stop()
                    base = motion.pos
                    startCard = motion.pos.rounded()
                    touched()
                }
                let dy = Double(v.translation.height)
                if abs(dy) > 6 { dragged = true }
                // р7: шаг 0 (раскладка ещё не встала) — деление дало бы бесконечность, Int(…) в StripTrack уронил бы приложение
                if dragged, pitch > 0, let b = base { motion.follow(b - dy / pitch) }
            }
            .onEnded { v in
                defer { base = nil; dragged = false; caught = false; released() }
                guard n > 0, pitch > 0 else { return }
                if !dragged {
                    // птички: на одну карточку
                    if peek > 0, n > 1, v.location.y < peek + 3 || v.location.y > height - peek - 3 {
                        Haptics.tap(); motion.glide(to: goal + (v.location.y < height / 2 ? -1 : 1)); return
                    }
                    if caught { motion.glide(to: motion.pos.rounded()); return }
                    let j = Int((Double(v.location.y - peek) / pitch + motion.pos - Double(row)).rounded(.down))
                    if j == Int(motion.pos.rounded()) { tapped(cards[LoopMath.wrap(j, n)]) } else { Haptics.tap(); motion.glide(to: Double(j)) }
                    return
                }
                let speed = -Double(v.velocity.height) / pitch
                motion.glide(to: LoopMath.landing(pos: motion.pos, start: startCard, velocity: speed), velocity: speed)
            }
    }

    /// под рамку встала другая карточка
    private func centered(_ c: Int) {
        guard ready == key, cards.indices.contains(c) else { return }
        if !auto, motion.moving || dragged { Haptics.click() }
        focus(cards[c].id)
    }

    /// жест прервала система (звонок, второй палец): лента встаёт на целую карточку
    private func settle() {
        guard base != nil else { return }
        base = nil; dragged = false; caught = false
        released()
        if !motion.moving { motion.glide(to: motion.pos.rounded()) }
    }

    private func reveal() {
        base = nil; dragged = false; ready = key
        motion.set(Double(cards.firstIndex { $0.id == focused } ?? 0))
        if focused == nil, let f = cards.first { focus(f.id) }
    }
}

/// карточки видны только между птичками; по бокам запас, как у окна
private struct StripPane: View {
    let peek: CGFloat
    var body: some View { Rectangle().fill(.black).padding(.vertical, max(0, peek - 2)).padding(.horizontal, -10) }
}

/// окно ленты: по бокам с запасом, чтобы тень рамки не резалась
private struct StripWindow: Shape {
    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: -10, dy: -2)) }
}
