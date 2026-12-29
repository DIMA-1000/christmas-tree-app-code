import SwiftUI

/// Низ показа без слов (владелец 24.12) — общий с финалом «С друзьями» (FinaleShareBar): у левого края «Сохранить» (квадрат со стрелкой вниз)
/// в Фото телефона; между ним и затвором — «Отправить»: капсула со значками мессенджеров по стране (шторка мессенджеров → картинка туда);
/// справа от затвора «Поделиться» (стрелка вверх) — меню iPhone. Уходит вся картинка: фон, ёлка, снег и название.
/// р8 (владелец 24.12): картинка рисуется в фоне сразу при открытии показа (ShowPicture) — кнопки отдают готовую мгновенно;
/// нажали раньше — розовое кольцо на нажатой кнопке, пока та же картинка дорисовывается
struct ShowKeys: View {
    let model: EditorModel
    @ObservedObject var back: ShowBack
    let layout: DecorLayout
    /// готовая картинка — открыть меню отправки
    let send: (URL) -> Void
    /// готовая картинка — в этот мессенджер
    let chat: (String, URL) -> Void
    @StateObject private var picture = ShowPicture()
    @ObservedObject private var snow = SnowChoice.shared
    @State private var note = GalleryNote()
    @State private var busy = false
    /// какая кнопка ждёт картинку и сколько (примерно) нарисовано
    @State private var wait: (FinaleShareBar.Key, Double)?
    /// отложенный заказ картинки: после открытия показа и после смены фона
    @State private var soon: Task<Void, Never>?

    var body: some View {
        let lo = layout, d = lo.showDisc
        ZStack(alignment: .topLeading) {
            // капсула на 3 значка: между «Сохранить» и затвором; пока шторка открыта, показ стоит
            FinaleShareBar(disc: d, chatRoom: ChatKey.width(3, disc: d), size: lo.size, tight: lo.small, spots: { lo.showSpots(chat: $0) },
                           wait: wait, busy: busy, opening: { back.close() }, chat: { picked($0, $1) }, share: { share() }, save: { save() })
            NotePlate(note: note).frame(maxWidth: lo.size.width - 48).position(x: lo.size.width / 2, y: lo.showPoint.y - lo.shutter / 2 - 34)
        }
        .frame(width: lo.size.width, height: lo.size.height)
        // картинка — сразу, как показ раскрылся (0,4 с: не мешать его появлению)
        .onAppear { later(0.4) }
        .onDisappear { soon?.cancel(); soon = nil; picture.drop() }
        // другой фон или снег: прежняя картинка не годится; пока «Auto» листает фоны — рисовать только по нажатию
        .onChange(of: back.shown) { _, _ in picture.drop(); if !back.auto { later(0.8) } }
        .onChange(of: back.auto) { _, on in if !on { later(0.8) } }
        .onChange(of: snow.kind) { _, _ in picture.drop(); later(0.8) }
    }

    /// заказать картинку через seconds, если показ ещё открыт
    private func later(_ seconds: Double) {
        soon?.cancel()
        soon = Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, model.lit else { return }
            picture.prepare(ShowPicture.key(model, back: back), catalog: model.catalog)
        }
    }

    /// в шторке «Отправить» выбран мессенджер: картинка — туда
    private func picked(_ id: String, _ page: UIViewController?) {
        guard !busy else { return }
        Task {
            await MediaSend.settle(page)
            guard let u = await take(.send) else { return }
            // пока картинка рисовалась, показ могли закрыть или открыть поверх другое окно
            guard model.lit, TopController.stays(page) else {
                ShareFile.remove(u)
                if !back.open { model.runShow() }
                return
            }
            back.close(); model.holdShow(); chat(id, u)
        }
    }

    /// копия готовой картинки; не готова — кольцо на кнопке k, пока та же картинка дорисовывается
    private func take(_ k: FinaleShareBar.Key) async -> URL? {
        busy = true
        back.close()
        model.holdShow()
        soon?.cancel()
        let ring = picture.ready ? nil : Task { await spin(k) }
        let u = await picture.copy(ShowPicture.key(model, back: back), catalog: model.catalog)
        ring?.cancel()
        wait = nil
        busy = false
        if u == nil { note.say(L("shot.failed")); if !back.open { model.runShow() } }
        return u
    }

    /// кольцо ожидания: картинка рисуется около 1,5 с — кольцо идёт по времени и ждёт у конца
    private func spin(_ k: FinaleShareBar.Key) async {
        let t0 = Date()
        while !Task.isCancelled {
            wait = (k, min(0.92, Date().timeIntervalSince(t0) / 1.6))
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }

    private func save() {
        guard !busy else { return }
        Task {
            guard let u = await take(.save) else { return }
            busy = true
            let r = await Snapshot.save(u)
            ShareFile.remove(u)
            busy = false
            if r == .saved { Haptics.ok() }
            note.say(L(r == .saved ? "saved" : (r == .noAccess ? "no.access" : "no.space")))
            if !back.open { model.runShow() }
        }
    }

    private func share() {
        guard !busy else { return }
        let page = TopController.find()
        Task {
            guard let u = await take(.share) else { return }
            // пока картинка рисовалась, показ могли закрыть, открыть подарок или окно покупки
            guard model.lit, TopController.stays(page) else {
                ShareFile.remove(u)
                if !back.open { model.runShow() }
                return
            }
            back.close(); model.holdShow(); send(u)
        }
    }
}
