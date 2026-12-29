import SwiftUI

/// Показ: фон, ёлка как можно крупнее (ветки почти до краёв), огни и снег (без фона — ещё и луна), внизу без слов «Сохранить»,
/// «Отправить» (значки мессенджеров) и «Поделиться»,
/// справа подарок с фонами, справа вверху «i» — что значит каждая кнопка.
/// Существует только пока идёт показ. Выход: «‹» слева вверху, свайп от левого края или затвор со стрелкой. Касание мимо кнопок сворачивает столбик фонов
struct MainShow: View {
    @ObservedObject var model: EditorModel
    let back: ShowBack
    let layout: DecorLayout
    let lang: String

    var body: some View {
        ZStack {
            if model.lit {
                ShowStage(model: model, back: back, layout: layout, lang: lang, send: { share($0) }, chat: { chat($0, $1) })
                    .transition(.scale(scale: 0.86).combined(with: .opacity))
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .allowsHitTesting(model.lit)
        .onChange(of: model.lit) { _, on in if !on { back.close() } }
    }

    /// обычное меню iPhone; пока оно открыто, показ стоит на месте, закрыли — идёт дальше
    private func share(_ u: URL) {
        model.sending = true
        Task {
            // WebP перекодируется в фоне; меню открывается в конце photo
            await ShareSheet.photo(u)
            while ShareSheet.isOpen { try? await Task.sleep(nanoseconds: 300_000_000) }
            model.sending = false
            model.runShow()
        }
    }

    /// мессенджер из шторки «Отправить»: картинка в JPEG — туда (MediaSend); пока его окно открыто, показ стоит
    private func chat(_ id: String, _ u: URL) {
        model.sending = true
        Task {
            let page = TopController.find()
            if let j = await ShareSheet.jpeg(u) {
                if TopController.stays(page) { await MediaSend.send(id, file: j, video: false) } else { ShareFile.remove(j) }
            }
            try? await Task.sleep(nanoseconds: 300_000_000)
            while model.lit, ShareSheet.isOpen || !TopController.isClear { try? await Task.sleep(nanoseconds: 300_000_000) }
            model.sending = false
            model.runShow()
        }
    }
}

private struct ShowStage: View {
    let model: EditorModel
    @ObservedObject var back: ShowBack
    let layout: DecorLayout
    let lang: String
    let send: (URL) -> Void
    let chat: (String, URL) -> Void
    /// шторка «i» и снимок экрана под ней
    @State private var info = false
    @State private var under: UIImage?

    var body: some View {
        // ёлка-фото приносит свой фон во весь экран: фонов показа, луны и тени у неё нет
        let full = layout.size, shape = model.catalog.shape(model.tree), r = layout.showTree(shape), own = shape.photo != nil
        ZStack(alignment: .topLeading) {
            BackView(id: own ? ShowBack.none : back.shown, size: full).contentShape(Rectangle())
            Color.clear.contentShape(Rectangle()).onTapGesture { back.close() }
            if !own {
                FloorShadow(scene: r, shape: shape, light: back.shown == ShowBack.none)
                if back.shown == ShowBack.none, ShowMoon.needed(model.state) { MoonView(size: full).transition(.opacity) }
                // р9 (владелец 24.12): половина снега — за ёлкой
                ShowSnow(size: full, depth: .back)
            }
            // картинки — те же, что уже в памяти для обычной ёлки
            SceneView(state: model.state, catalog: model.catalog, width: r.width, lit: true, artWidth: layout.scene.width).equatable()
                .offset(x: r.minX, y: r.minY).allowsHitTesting(false).accessibilityHidden(true)
            // 23.12: на показе — тот же снег, что выбран кнопками. р9: вторая половина — спереди, по ёлке; у ёлки-фото (фон свой) — весь снег спереди
            ShowSnow(size: full, depth: own ? .all : .front)
            ShowKeys(model: model, back: back, layout: layout, send: send, chat: chat)
            if !own { GiftRail(back: back, layout: layout, lang: lang) }
            // место — как у «‹» на других страницах: под строкой часов, у левого края
            BackKey { model.stopShow() }
                .position(x: layout.small ? 31 : 35, y: layout.top + (layout.small ? 25 : 29))
            // пока шторка открыта, показ стоит (runShow ждёт, пока поверх ничего нет)
            InfoKey(disc: BackKey.disc) { back.close(); under = UnderSheet.take(); info = true }
                .position(layout.showInfo)
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading)
        .clipped()
        .edgeBack { model.stopShow() }
        .pageInfo($info, under: under) { lines(own) }
        .onChange(of: info) { _, on in if !on { under = nil } }
        .animation(.easeInOut(duration: 0.35), value: back.shown)
    }
}

extension ShowStage {
    /// шторка «i»: каждая кнопка показа и что она делает
    func lines(_ own: Bool) -> [InfoLine] {
        var out: [InfoLine] = [
            .disc("info.back.show", symbol: "chevron.left"),
            .disc("info.save.picture", symbol: "square.and.arrow.down"),
            InfoLine("info.chat.picture") { ChatKey.face(3, disc: 32) },
            .disc("info.share.picture", symbol: "square.and.arrow.up"),
            InfoLine("info.shutter.show") {
                ArtImage(path: "ui/shutter_up", points: 60, hold: true).frame(width: 42, height: 42)
                    .overlay {
                        ZStack {
                            Circle().fill(Color(hex: 0xFEFEFC)).frame(width: 19, height: 19)
                            Image(systemName: "arrow.uturn.backward").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.plum)
                        }
                    }
            },
        ]
        if !own {
            out.append(InfoLine("info.gift") { ArtImage(path: "modern/pairs/one_20", points: 38, lane: .strip).frame(width: 38, height: 38) })
        }
        return out
    }
}

/// Снег показа: выбранный кнопками снега; depth — за ёлкой или спереди (StageSnow)
private struct ShowSnow: View {
    let size: CGSize
    let depth: SnowDepth
    @ObservedObject private var choice = SnowChoice.shared
    var body: some View { StageSnow(kind: choice.kind, size: size, depth: depth) }
}
