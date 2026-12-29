import SwiftUI

/// Шестерёнка: бесплатные приложения, покупка, настройки, помощь. Всё видно сразу, без прокрутки
struct SettingsPage: View {
    let theme: Theme
    let wipe: () -> Void
    let free: () -> Void
    let go: (AppSheet?) -> Void
    @ObservedObject private var lang = Lang.shared
    @ObservedObject private var shop = Shop.shared
    @Environment(\.openURL) private var openURL
    @State private var languages = false
    /// «Документы» раскрыты
    @State private var docs = false
    @State private var ask = false
    @State private var note: String?
    @State private var sending = false
    /// плашка «уже куплено» посередине
    @State private var owned: String?

    /// высота строки — от экрана, а не от шторки: пока её тянут вниз, строки не сжимаются. 568 — SE с крупным видом, 667 — SE
    private static var tall: CGFloat {
        let h = UIScreen.main.bounds.height
        return h < 600 ? 40 : h < 760 ? 44 : 48
    }
    /// высота всего меню: плашка сверху на 8 выше строки, семь строк, а когда куплено — шесть; подписи, отступы, версия
    static var natural: CGFloat { Shop.shared.stage == .full ? tall * 7 + 142 : tall * 8 + 148 }

    var body: some View {
        GeometryReader { g in
            ScrollViewReader { r in
                ScrollView {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) { parts(Self.tall) }.padding(.horizontal, 22).padding(.top, 28)
                        Spacer(minLength: 6)
                        Text(L("app.name") + " " + AppInfo.version + (shop.tester && shop.testOld ? " · " + L("test.old") : "")).font(.system(size: 12)).foregroundStyle(theme.soft).frame(height: 15).padding(.bottom, 8)
                            // р6: тест «старый пользователь» — скрыто, без строки в меню: долгое касание (3 с) номера версии, только TestFlight/песочница и отладка.
                            // В вышедшем приложении (App Store, окружение Production) не работает и не видно
                            .onLongPressGesture(minimumDuration: 3) { if shop.tester { shop.setTestOld(!shop.testOld); Haptics.ok() } }
                    }
                    .frame(maxWidth: .infinity, minHeight: g.size.height)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: docs) { _, on in
                    guard on else { return }
                    // текст раскрылся — показать его целиком
                    Task { try? await Task.sleep(nanoseconds: 240_000_000); withAnimation { r.scrollTo("docs", anchor: .bottom) } }
                }
            }
        }
        .overlay { if let owned { OwnedNote(title: owned, theme: theme) { withAnimation(.easeOut(duration: 0.2)) { self.owned = nil } } } }
        // покупку вернули — сказать об этом
        .onChange(of: shop.stage) { _, now in if now == .full { withAnimation(.easeOut(duration: 0.2)) { owned = L("menu.fullDone") } } }
        // старая надпись о восстановлении не висит
        .onAppear { shop.note = nil }
        .onChange(of: lang.current) { _, _ in shop.note = nil }
        .alert(L("wipe.ask"), isPresented: $ask) {
            Button(L("no"), role: .cancel) {}
            Button(L("yes"), role: .destructive) { wipe(); go(nil) }
        } message: { Text(L("wipe.text")) }
    }

    /// Бесплатные приложения, ниже три части с подписями: покупка, настройки, помощь
    @ViewBuilder private func parts(_ tall: CGFloat) -> some View {
        FreePlate(title: L("free.title"), tall: tall + 8, theme: theme, action: free).equatable()
        head("menu.buy")
        // 22.12 (владелец): «Всё приложение навсегда» — 2 особые ёлки, все украшения, кисти и фоны одной покупкой
        if shop.stage != .full { GoldRow(title: L("menu.all"), price: shop.price, tall: tall) { go(.buy) }.equatable().padding(.bottom, 6) }
        group {
            if shop.stage == .full {
                row("checkmark.seal.fill", L("menu.fullDone"), tall, good: true) { owned = L("own.title") }
            } else {
                row("arrow.clockwise", L("pay.restore"), tall, value: shop.busy ? "…" : shop.note) { Task { await shop.restore() } }
            }
        }
        head("menu.settings")
        group {
            row("globe", L("menu.language"), tall, value: lang.current.flag + " " + lang.current.name, turn: languages) { languages.toggle(); docs = false }
            if languages { LanguageList(current: lang.current, theme: theme) { lang.choose($0) }.equatable() }
            line
            row("paperplane.fill", L("menu.friend"), tall, value: sending ? "…" : nil) { friend() }
        }
        head("menu.help")
        group {
            row("envelope.fill", L("menu.support"), tall, value: note) { mail() }
            line
            VStack(spacing: 0) {
                row("doc.text.fill", L("menu.docs"), tall, turn: docs) { docs.toggle(); languages = false }
                if docs {
                    PrivacyNote(text: L("privacy.text"), link: L("menu.privacy"), theme: theme).equatable()
                    line
                    row("doc.plaintext.fill", L("menu.terms"), tall) { if let u = AppInfo.terms { openURL(u) } }
                }
            }
            .id("docs")
            line
            row("trash.fill", L("menu.wipe"), tall, red: true) { ask = true }
        }
    }

    /// Подпись над частью меню
    private func head(_ key: String) -> some View {
        Text(L(key)).font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.soft).lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 15, maxHeight: 15, alignment: .leading).padding(.horizontal, 6).padding(.top, 6).padding(.bottom, 3)
            .accessibilityAddTraits(.isHeader)
    }

    /// Группа строк на полупрозрачной подложке
    private func group<C: View>(@ViewBuilder _ rows: () -> C) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 0) { rows() }
            .background(theme.plate, in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(theme.line, lineWidth: 0.6).allowsHitTesting(false))
    }

    private var line: some View { Rectangle().fill(theme.line).frame(height: 0.6).padding(.leading, 50) }

    private func row(_ symbol: String, _ title: String, _ tall: CGFloat, value: String? = nil, turn: Bool? = nil, red: Bool = false, good: Bool = false, _ action: @escaping () -> Void) -> some View {
        SettingsRow(symbol: symbol, title: title, value: value, turn: turn, red: red, good: good, tall: tall, theme: theme, action: action).equatable()
    }

    /// открытка с ёлкой и названием — в меню «Отправить» телефона
    private func friend() {
        guard !sending else { return }
        sending = true
        let page = TopController.find()
        Task {
            let card = await FriendCard.make()
            sending = false
            // меню шестерёнки закрыли или открыли другое окно — отправлять уже некуда
            if let card, TopController.stays(page) { ShareSheet.show([card]) }
        }
    }

    private func mail() {
        guard !AppInfo.support.isEmpty, let u = URL(string: "mailto:" + AppInfo.support) else { return }
        // почты в телефоне нет — показываем адрес
        openURL(u) { ok in if !ok { withAnimation { note = AppInfo.support } } }
    }
}

/// «Бесплатные приложения»: сразу видно картинки всех четырёх; открывает голубой шкаф
struct FreePlate: View, Equatable {
    let title: String
    let tall: CGFloat
    let theme: Theme
    let action: () -> Void

    static func == (a: FreePlate, b: FreePlate) -> Bool { a.title == b.title && a.tall == b.tall && a.theme == b.theme }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous), side = min(30, tall - 18)
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 8) {
                HStack(spacing: 3) {
                    ForEach(FreeHub.Page.allCases) { ArtImage(path: "free/" + $0.art, points: side).frame(width: side, height: side) }
                }
                // не мельче 14: длинный язык — в 2 строки
                Text(title).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(theme.ink)
                    .multilineTextAlignment(.leading).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.forward").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.soft).padding(.leading, 4)
            }
            // компактная, как жёлтая «Всё приложение навсегда» под ней: по надписи и картинкам, не во всю ширину
            .padding(.leading, 10).padding(.trailing, 12).frame(minHeight: tall, maxHeight: tall)
            .background(theme.accent.opacity(0.45), in: shape)
            .overlay(shape.strokeBorder(theme.mark.opacity(0.6), lineWidth: 0.8))
            .contentShape(shape)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(title).accessibilityIdentifier("key.free")
    }
}
