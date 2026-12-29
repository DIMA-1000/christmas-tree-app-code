import SwiftUI

/// Низ готовой ёлки (владелец 24.12) — один и тот же в показе одиночной ёлки (ShowKeys) и в финале «С друзьями» (FriendsFinale), без слов:
/// «Отправить» — сиреневая капсула со значками мессенджеров страны, как кнопка приглашения на главном экране (шторка мессенджеров →
/// картинка или ролик туда); «Поделиться» (квадрат со стрелкой вверх) — меню iPhone; «Сохранить» (стрелка вниз) — в Фото;
/// в финале с друзьями ещё зелёная круговая стрелка — на главный экран, новая ёлка одному или с друзьями.
/// Места кнопок даёт раскладка экрана (spots) по ширине капсулы
struct FinaleShareBar: View {
    /// какая кнопка ждёт картинку или ролик
    enum Key { case send, share, save }

    /// кружки и высота капсулы
    let disc: CGFloat
    /// сколько места капсуле: значков влезает от 3 до 5 (ChatSize)
    let chatRoom: CGFloat
    let size: CGSize
    let tight: Bool
    let spots: (CGFloat) -> FinaleSpots
    /// кнопка ждёт ролик — сколько собрано
    var wait: (Key, Double)?
    /// пока картинка рисуется — кнопки не нажимаются
    var busy = false
    /// перед шторкой мессенджеров (показ сворачивает подарок)
    var opening: () -> Void = {}
    /// выбран мессенджер; страница, что была под шторкой, — дождаться её, прежде чем открывать мессенджер
    let chat: (String, UIViewController?) -> Void
    let share: () -> Void
    let save: () -> Void
    /// зелёная круговая стрелка — только в финале «С друзьями»
    var restart: (() -> Void)?

    /// шторка мессенджеров, снимок экрана под ней и страница под шторкой
    @State private var chatting = false
    @State private var under: UIImage?
    @State private var page: UIViewController?

    var body: some View {
        let d = disc, n = ChatSize.count(InviteSend.button.count, room: chatRoom, disc: d), at = spots(ChatSize.width(n, disc: d))
        ZStack(alignment: .topLeading) {
            ChatKey(disc: d, room: chatRoom, wait: progress(.send)) { open() }.position(at.send)
            IconKey(symbol: "square.and.arrow.up", label: "finale.share", id: "finale.share", disc: d, wait: progress(.share)) { share() }
                .position(at.share)
            IconKey(symbol: "square.and.arrow.down", label: "finale.save", id: "finale.save", disc: d, wait: progress(.save)) { save() }
                .position(at.save)
            if let restart, let p = at.restart { NewTreeKey(disc: d, action: restart).position(p) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .disabled(busy)
        .chatSheet($chatting, under: under, tight: tight, screen: size.width) { picked($0) }
        .onChange(of: chatting) { _, on in if !on { under = nil } }
    }

    private func progress(_ k: Key) -> Double? {
        guard let wait, wait.0 == k else { return nil }
        return wait.1
    }

    /// «Отправить»: шторка со всеми мессенджерами
    private func open() {
        guard !busy else { return }
        opening()
        page = TopController.find()
        under = UnderSheet.take()
        chatting = true
    }

    /// в шторке выбран мессенджер: шторка уходит, картинка или ролик — туда
    private func picked(_ id: String) {
        chatting = false
        chat(id, page)
    }
}
