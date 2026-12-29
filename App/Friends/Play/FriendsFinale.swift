import SwiftUI

/// Финал: серые пятна тают, ёлка раскрывается целиком в полных огнях, салют и снег, потом повтор «кто что повесил» со значками.
/// Касание пропускает повтор. Внизу одна строка без слов (владелец 24.12): «Отправить» — капсула со значками мессенджеров по стране
/// (шторка мессенджеров → ролик туда), «Поделиться» (квадрат со стрелкой вверх — меню iPhone), «Сохранить» (стрелка вниз — в Фото),
/// зелёная круговая стрелка — на главный экран, новая ёлка одному или с друзьями.
/// 23.12 (владелец): ёлка почти до краёв экрана; слева — снег для ролика (можно сохранить несколько раз с разным снегом);
/// справа вверху (напротив «‹») «i» — что значит каждая кнопка; левее неё флажок — App Store 1.2: скрыть украшения друзей
/// (на экране и в ролике только мои) или пожаловаться письмом
struct FriendsFinale: View {
    @ObservedObject var play: FriendsPlay
    @ObservedObject var film: FriendsFilm
    let layout: FriendsLayout
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase

    /// пятна ещё видны, ёлка — на месте, где её украшали
    @State private var melting = true
    @State private var melted = false
    /// все украшения по порядку и готовая ёлка
    @State private var list: [FriendsPlacement] = []
    @State private var whole = SceneState(tree: "modern")
    /// повтор: ёлка с первыми украшениями; nil — вся
    @State private var partial: SceneState?
    @State private var badges: [FriendsBadge] = []
    @State private var boom: Date?
    @State private var run: Task<Void, Never>?
    @State private var want: Want?
    @State private var note = GalleryNote()
    @State private var back = "bg1"
    /// окно флажка: скрыть или пожаловаться
    @State private var asking = false
    /// украшения друзей скрыты: на экране, в повторе и в ролике — только мои
    @State private var onlyMine = false
    /// снег ролика и экрана финала: сначала — снег создателя ёлки; выбирают слева
    @State private var snow: SnowKind?
    @State private var snowWait: Task<Void, Never>?
    /// р10: поздно пришли вещи — ролик пересобирается один раз, по последнему состоянию (пачка обновлений подряд — одна сборка)
    @State private var later: Task<Void, Never>?
    /// шторка «i» и снимок экрана под ней
    @State private var info = false
    @State private var infoUnder: UIImage?
    /// страница, что была под шторкой мессенджеров
    @State private var chatPage: UIViewController?
    @Environment(\.openURL) private var openURL

    /// что ждёт готовый ролик: мессенджер из шторки, меню iPhone «Поделиться», Фото
    private enum Want: Equatable {
        case chat(String), share, save
    }

    /// 23.12: фон и снег создателя ёлки (как в ролике)
    private var look: SceneLook { play.state?.look?.scene ?? SceneLook.mine }

    var body: some View {
        let lo = layout, tree = play.state?.tree ?? whole.tree, shape = play.catalog.shape(tree)
        let rf = lo.endTree(shape), rd = lo.scene(shape), k = rf.width > 0 ? rd.width / rf.width : 1
        ZStack(alignment: .topLeading) {
            BackView(id: back, size: lo.size)
            Sky(colors: play.catalog.tree(tree).sky).frame(width: lo.size.width, height: lo.size.height).opacity(melting ? 1 : 0)
            if !melting {
                FloorShadow(scene: rf, shape: shape, light: back == ShowBack.none)
                if back == ShowBack.none, ShowMoon.needed(whole) { MoonView(size: lo.size).transition(.opacity) }
                // р9 (владелец 24.12): половина снега — за ёлкой
                StageSnow(kind: snow, size: lo.size, depth: .back)
            }
            ZStack(alignment: .topLeading) {
                SceneView(state: melting ? mine(tree) : (partial ?? whole), catalog: play.catalog, width: rf.width, lit: !melting).equatable()
                // чужие места (до финала они были только серыми) тают, и ёлка раскрывается целиком; серое того же тона, что при украшении
                if melting {
                    ZStack {
                        FriendsSpotsView(mask: play.spots.lines, strength: FriendsSpots.faint, dark: true, size: rf.size, tree: tree)
                        FriendsSpotsView(mask: play.spots.toys, strength: FriendsSpots.strength, dark: true, size: rf.size, tree: tree)
                    }
                    .opacity(melted ? 0 : 1)
                }
                ForEach(badges) { b in FriendsBadgeView(badge: b).position(x: CGFloat(b.x) * rf.width, y: CGFloat(b.y) * rf.height) }
            }
            .frame(width: rf.width, height: rf.height, alignment: .topLeading)
            .scaleEffect(melting ? k : 1, anchor: .topLeading)
            .offset(x: melting ? rd.minX : rf.minX, y: melting ? rd.minY : rf.minY)
            .allowsHitTesting(false).accessibilityHidden(true)
            // р9: вторая половина снега — спереди, по ёлке и украшениям
            if !melting { StageSnow(kind: snow, size: lo.size, depth: .front) }
            if let boom, !calm { FriendsSaluteView(start: boom, size: lo.size) }
            // касание пропускает повтор
            if partial != nil {
                Color.clear.contentShape(Rectangle()).frame(width: lo.size.width, height: lo.size.height).onTapGesture { skip() }
                    .accessibilityHidden(true)
            }
            if !melting {
                keys.transition(.opacity)
                FinaleSnowColumn(layout: lo, chosen: snow) { pick($0) }.transition(.opacity)
            }
            NotePlate(note: note).frame(maxWidth: lo.size.width - 48).position(x: lo.size.width / 2, y: lo.endRow - lo.endKey / 2 - 30)
            BackKey(disc: lo.backDisc) { close() }.position(lo.back)
            if !melting {
                InfoKey(disc: lo.backDisc) { infoUnder = UnderSheet.take(); info = true }
                    .position(lo.endInfo)
                    .transition(.opacity)
            }
            // флажок — только если на ёлке были друзья
            if !melting, friends, !onlyMine || !AppInfo.support.isEmpty {
                GlassKey(symbol: onlyMine ? "eye.slash" : "flag", label: "friends.report.send", dark: true, flat: true, disc: lo.backDisc) { asking = true }
                    .position(lo.endFlag)
                    .transition(.opacity)
            }
        }
        .frame(width: lo.size.width, height: lo.size.height, alignment: .topLeading)
        .clipped()
        .confirmationDialog(L("friends.report"), isPresented: $asking, titleVisibility: .visible) {
            if !onlyMine { Button(L("friends.hide")) { hideFriends() } }
            if !AppInfo.support.isEmpty {
                Button(L("friends.report.send"), role: .destructive) { report() }
            }
        }
        .pageInfo($info, under: infoUnder) { infoLines }
        .onChange(of: info) { _, on in if !on { infoUnder = nil } }
        .onAppear { begin() }
        .onDisappear { run?.cancel(); run = nil; snowWait?.cancel(); snowWait = nil; later?.cancel(); later = nil }
        .onChange(of: play.state?.rev) { _, _ in fresh() }
        .onChange(of: film.url) { _, u in if u != nil { granted() } }
        .onChange(of: film.failed) { _, f in if f, want != nil { want = nil; note.say(L("shot.failed")) } }
        .onChange(of: phase) { _, p in away(p) }
    }

    // MARK: ход финала

    /// моё — то, что было на экране украшения
    private func mine(_ tree: String) -> SceneState {
        var s = SceneState(tree: tree)
        s.items = play.toys
        s.strands = play.lines
        return s
    }

    /// украшения друзей скрыты — остаются только мои
    private func shown(_ s: FriendsState) -> FriendsState {
        guard onlyMine else { return s }
        var t = s
        t.placements = s.placements.filter { $0.no == s.me.no }
        return t
    }

    /// р8/р10: новое состояние с сервера; ролик собирается с самого открытия. Поменялся состав ёлки (поздно пришли вещи, другие вещи
    /// при том же числе) — ролик собирается заново один раз, когда обновления успокоились; ролик ждут — сразу.
    /// Тот же состав — prepare ничего не делает: готовый ролик остаётся
    private func fresh() {
        refresh()
        later?.cancel()
        later = Task { @MainActor in
            if want == nil { try? await Task.sleep(nanoseconds: 700_000_000) }
            if Task.isCancelled { return }
            later = nil
            makeFilm()
            if want != nil { film.hurry() }
        }
    }

    private func refresh() {
        guard let s = play.state.map(shown) else { return }
        list = FriendsReel.order(s.placements)
        whole = FriendsScene.scene(tree: s.tree, list, catalog: play.catalog)
    }

    private func begin() {
        back = look.back
        snow = look.snowKind
        refresh()
        run?.cancel()
        // р8 (владелец 24.12: «Поделиться» ждала ~30 с): ролик собирается в фоне сразу, пока ёлка раскрывается и идёт повтор
        makeFilm()
        // без движения: сразу готовая ёлка, без салюта и повтора
        if calm { melting = false; return }
        run = Task { await open() }
    }

    private func open() async {
        try? await Task.sleep(nanoseconds: 250_000_000)
        withAnimation(.easeInOut(duration: 0.9)) { melted = true }
        try? await Task.sleep(nanoseconds: 900_000_000)
        if Task.isCancelled { return }
        withAnimation(.spring(response: 0.75, dampingFraction: 0.86)) { melting = false }
        Haptics.ok()
        boom = Date()
        note.say(L("friends.ready"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        if Task.isCancelled { return }
        try? await Task.sleep(nanoseconds: 3_300_000_000)
        if Task.isCancelled { return }
        await replay()
    }

    /// повтор «кто что повесил»: ёлка пустеет и наряжается заново по порядку, у каждого украшения на миг значок автора
    private func replay() async {
        // р7: свой список на весь повтор — новое состояние с сервера (refresh) меняет list, а шаги посчитаны по этому
        let list = self.list
        guard let s = play.state, !list.isEmpty else { return }
        var emblems: [Int: String] = [:]
        for m in s.members { emblems[m.no] = m.emblem }
        let times = FriendsReel.times(list.count, from: 0.6, to: 12)
        // на iPhone SE реже: одна перестройка на несколько украшений
        let steps = FriendsReel.steps(times, every: layout.small ? 0.2 : 0.12), life = FriendsReel.badgeLife(list.count)
        withAnimation(.easeOut(duration: 0.35)) { partial = SceneState(tree: s.tree); badges = [] }
        let t0 = Date()
        var from = 0
        for st in steps {
            let wait = st.at - Date().timeIntervalSince(t0)
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            if Task.isCancelled { return }
            let now = Date()
            var fresh: [FriendsBadge] = []
            let upTo = min(list.count, max(from, st.upTo))
            for p in list[from..<upTo] {
                guard let no = p.no, let e = emblems[no], let at = FriendsReel.badge(p), !fresh.contains(where: { $0.id == p.uid }) else { continue }
                fresh.append(FriendsBadge(id: p.uid, x: at.x, y: at.y, emblem: e, born: now))
            }
            from = upTo
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                partial = FriendsScene.scene(tree: s.tree, Array(list.prefix(upTo)), catalog: play.catalog)
                badges.removeAll { now.timeIntervalSince($0.born) > life }
                // значок одного украшения — один (повторный id в ForEach недопустим)
                badges.removeAll { b in fresh.contains { $0.id == b.id } }
                badges += fresh
            }
        }
        try? await Task.sleep(nanoseconds: UInt64(life * 1_000_000_000))
        if Task.isCancelled { return }
        withAnimation(.easeOut(duration: 0.3)) { badges = []; partial = nil }
    }

    private func skip() {
        run?.cancel()
        run = nil
        withAnimation(.easeOut(duration: 0.3)) { partial = nil; badges = [] }
    }

    // MARK: ролик

    private func makeFilm() { if let s = play.state { film.prepare(shown(s), catalog: play.catalog, snow: snow?.rawValue ?? SnowChoice.off) } }

    /// другой снег: на экране сразу, прежний ролик стирается; новый собирается, когда выбор успокоился (или сразу по «Сохранить»/«Отправить»).
    /// Сохранённый раньше ролик остаётся в Фото — так можно сохранить несколько роликов с разным снегом
    private func pick(_ k: SnowKind?) {
        guard k != snow else { return }
        withAnimation(.easeInOut(duration: 0.4)) { snow = k }
        // р8: ролик собирается с открытия финала — другой снег и во время раскрытия ёлки стирает прежний
        film.drop()
        snowWait?.cancel()
        snowWait = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            if !Task.isCancelled { makeFilm(); if want != nil { film.hurry() } }
        }
    }

    private var friends: Bool { (play.state?.members.count ?? 0) > 1 }

    /// шторка «i»: каждая кнопка страницы и что она делает
    private var infoLines: [InfoLine] {
        var out: [InfoLine] = [
            .disc("info.back.friends", symbol: "chevron.left"),
            InfoLine("info.snow.film") { SnowFace(kind: .pink, on: true, side: 34).frame(width: 34, height: 34) },
            InfoLine("info.chat.film") { ChatKey.face(3, disc: 32) },
            .disc("info.share.film", symbol: "square.and.arrow.up"),
            .disc("info.save.film", symbol: "square.and.arrow.down"),
            InfoLine("info.new.main") { NewTreeKey.face(36) },
        ]
        if friends { out.append(.disc("info.flag", symbol: "flag")) }
        return out
    }

    // MARK: флажок (App Store 1.2)

    /// скрыть украшения друзей: ёлка, повтор и ролик — только с моими; прежний ролик стирается и собирается заново
    private func hideFriends() {
        run?.cancel()
        run = nil
        withAnimation(.easeOut(duration: 0.3)) { onlyMine = true; partial = nil; badges = [] }
        refresh()
        film.drop()
        // прежний «последний ролик» (его отправляет ретро-квест) — тоже с друзьями: стереть, новый ляжет на его место
        Task.detached(priority: .utility) { try? FileManager.default.removeItem(at: FriendsFilm.lastURL) }
        makeFilm()
    }

    /// письмо в поддержку с кодом ёлки; почты в телефоне нет — показываем адрес
    private func report() {
        guard !AppInfo.support.isEmpty else { return }
        let s = play.state
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = AppInfo.support
        c.queryItems = [URLQueryItem(name: "subject", value: "Report: tree \(s?.code ?? "") \(s?.id.prefix(8) ?? "")")]
        guard let u = c.url else { note.say(AppInfo.support); return }
        openURL(u) { ok in if !ok { note.say(AppInfo.support) } }
    }

    /// в шторке «Отправить» выбран мессенджер: ролик (готовый или когда соберётся) — туда
    private func picked(_ id: String, _ page: UIViewController?) {
        chatPage = page
        ask(.chat(id))
    }

    /// ролик готов — сразу; нет — ждём ту же сборку (поднять ей приоритет), вторая не начинается (prepare её не начнёт)
    /// р10: сначала prepare — готовый ролик по прежнему составу (поздно пришли вещи, пересборка ещё ждёт) не отдаётся, а собирается заново сразу
    private func ask(_ w: Want) {
        later?.cancel()
        later = nil
        makeFilm()
        if film.url != nil { act(w) } else { want = w; film.hurry() }
    }

    /// р8: ушли в фон — сборку остановить (кодер видео там недоступен, файл удаляется); вернулись — собрать заново.
    /// Готовый ролик остаётся. Кто ждал ролик — дождётся новой сборки
    private func away(_ p: ScenePhase) {
        if p == .background, film.making { film.drop() }
        // р10: сборка упала, пока уходили в фон (кодер уже недоступен) — тоже собрать заново
        if p == .active, !film.making, film.url == nil {
            makeFilm()
            if want != nil { film.hurry() }
        }
    }

    /// ролик готов, а его ждали
    private func granted() {
        guard let w = want else { return }
        want = nil
        act(w)
    }

    private func act(_ w: Want) {
        Task {
            switch w {
            case .chat(let id): await toChat(id)
            case .share: await share()
            case .save: await keep()
            }
        }
    }

    private func toChat(_ id: String) async {
        await MediaSend.settle(chatPage)
        guard let u = await film.copy() else { note.say(L("shot.failed")); return }
        await MediaSend.send(id, file: u, video: true)
    }

    private func share() async {
        guard let u = await film.copy() else { note.say(L("shot.failed")); return }
        ShareSheet.show([u])
    }

    private func keep() async {
        let r = await film.save()
        if r == .saved { Haptics.ok() }
        note.say(L(r == .saved ? "saved" : (r == .noAccess ? "no.access" : "no.space")))
    }

    // MARK: кнопки

    /// общий низ готовой ёлки (FinaleShareBar): капсула мессенджеров, «Поделиться», «Сохранить», зелёная стрелка — одной строкой по центру
    private var keys: some View {
        let lo = layout
        return FinaleShareBar(disc: lo.endDisc, chatRoom: lo.endChatRoom, size: lo.size, tight: lo.small, spots: { lo.endSpots(chat: $0) },
                              wait: waiting, chat: { picked($0, $1) }, share: { ask(.share) }, save: { ask(.save) },
                              restart: { play.store.again() })
    }

    /// какая кнопка ждёт ролик и сколько собрано
    private var waiting: (FinaleShareBar.Key, Double)? {
        guard let want, film.making else { return nil }
        switch want {
        case .chat: return (.send, film.progress)
        case .share: return (.share, film.progress)
        case .save: return (.save, film.progress)
        }
    }
}

/// Значок автора над только что повешенным
struct FriendsBadge: Identifiable, Equatable {
    let id: String
    /// доли сцены
    let x: Double
    let y: Double
    let emblem: String
    let born: Date
}

private struct FriendsBadgeView: View {
    let badge: FriendsBadge

    var body: some View {
        ArtImage(path: ArtPath.item(.heart, badge.emblem, set: ""), points: 24, hold: true)
            .frame(width: 24, height: 24)
            .background(Circle().fill(.black.opacity(0.36)).frame(width: 30, height: 30))
            .transition(.scale(scale: 0.4).combined(with: .opacity))
    }
}
