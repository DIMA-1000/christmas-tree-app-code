import SwiftUI

/// Начало шторки: одна тонкая строка «за 30 минут · до 30 человек», «Создать ёлку», ниже — код друга.
/// р10 (владелец 24.12): кнопки «Войти» нет — пятая цифра сразу входит в ёлку (тот же запрос join); пока проверяется — маленький кружок.
/// Ошибка — короткая надпись, цифры остаются: исправил цифру — проверка снова
struct FriendsEntry: View {
    let flow: MainFlow
    @ObservedObject var pages: Pages
    @ObservedObject private var store = FriendsStore.shared
    @State private var code = ""
    @State private var note: String?
    @State private var busy = false
    /// клавиатура поднята
    @State private var typing = false
    /// «Создать» или вход по коду так и не дошли без сети: рядом с «Нет связи» кнопка «Повторить»
    @State private var retry: Step?
    /// попытки «Создать» / «Войти»; шторку закрыли — новых попыток нет (уже отправленный запрос доводится до конца)
    @State private var work: Task<Void, Never>?
    /// номер последних попыток: закончившиеся старые не трогают новые
    @State private var turn = 0
    /// р6 (buy): купившему — страница «Выберите ёлку» перед созданием
    @State private var picking = false
    /// р7: «Создать» нажали — StoreKit проверяет покупку (доли секунды), второе нажатие не нужно
    @State private var checking = false
    /// сама проверка покупки: шторку закрыли или набирают код — отменяется, ёлка сама не создаётся
    @State private var asking: Task<Void, Never>?
    /// какую ёлку создавали: «Повторить» без сети создаёт её же, без повторного выбора
    @State private var made = FriendsTrees.basic
    @ObservedObject private var shop = Shop.shared

    private enum Step { case create, join }

    private let theme = Theme.main

    var body: some View {
        VStack(spacing: 12) {
            // одна тонкая строка без заголовка: «Одновременно с друзьями» уже написано на кнопке, которой сюда пришли (правило 12-04)
            Text(L("friends.time") + " · " + L("friends.people")).font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(theme.mark)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(L("friends.title") + ", " + L("friends.time") + ", " + L("friends.people"))
            TextKey(title: L("friends.create"), filled: true, theme: theme) { create() }
                .disabled(busy || checking).opacity(busy ? 0.4 : 1)
                .accessibilityIdentifier("friends.create")
            Text(L("friends.code")).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.soft).padding(.top, 6)
            FriendsCodeCells(code: $code, typing: $typing)
            result.frame(minHeight: 56)
        }
        .frame(maxWidth: .infinity)
        .task(id: code) { await look() }
        .onAppear { take() }
        .onChange(of: pages.link) { _, _ in take() }
        .onChange(of: code) { _, c in
            // «Повторить» для «Войти» относится к прежнему коду
            if !c.isEmpty || retry == .join { note = nil; retry = nil }
        }
        .onDisappear { stop() }
        .fullScreenCover(isPresented: $picking) {
            TreePick(trees: FriendsTrees.offer(flow.model.catalog, paid: shop.picks), catalog: flow.model.catalog,
                     pick: { t in picking = false; make(t) }, back: { picking = false })
        }
    }

    @ViewBuilder private var result: some View {
        if busy {
            // без сети — рядом «Нет связи. Пробуем ещё раз…»
            HStack(spacing: 10) {
                ProgressView().tint(.white)
                if let note { Text(note).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.soft).fixedSize(horizontal: false, vertical: true) }
            }
        } else if let retry, let note {
            HStack(spacing: 12) {
                Text(note).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.remove).fixedSize(horizontal: false, vertical: true)
                TextKey(title: L("friends.retry"), theme: theme) { retry == .create ? make(made) : join() }
                    .accessibilityIdentifier("friends.retry")
            }
            .transition(.opacity)
        } else if let text = note ?? (store.lost ? L("friends.gone") : nil) {
            Text(text).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.remove).multilineTextAlignment(.center)
        }
    }

    /// пришёл код из ссылки: входим сразу, без вопросов
    private func take() {
        guard let l = pages.link else { return }
        if code == l { pages.link = nil; join() } else { code = l }
    }

    /// р10: все пять цифр — сразу вход, без «Войти». Повторный набор того же кода, пока идёт вход, второй вход не запускает (run)
    private func look() async {
        // набирают другой код — прежние попытки «Создать» / входа больше не нужны
        stop()
        guard FriendsEntryRule.ready(code, busy: busy) else { return }
        if pages.link == code { pages.link = nil }
        join()
    }

    private func join() {
        let c = code
        guard c.count == FriendsRules.codeLength else { return }
        run(.join) { [store] in try await store.join(c) }
    }

    /// р6 (владелец 23.12): купил — сначала страница «Выберите ёлку», не купил — сразу зелёная. После создания ёлку не меняют.
    /// р7 (сборка 50): «купил» — только действительная покупка, которую StoreKit подтверждает прямо сейчас (Shop.confirm).
    /// Копия «куплено» в Связке ключей, квест, старый пользователь и начатые 3 дня страницу выбора не открывают
    private func create() {
        guard !busy, !checking else { return }
        checking = true
        asking = Task {
            let owned = await shop.confirm()
            checking = false
            asking = nil
            guard !Task.isCancelled else { return }
            if FriendsTrees.offer(flow.model.catalog, paid: owned).count > 1 { Haptics.tap(); picking = true; return }
            make(FriendsTrees.basic)
        }
    }

    private func make(_ picked: String) {
        let tree = FriendsTrees.create(picked, flow.model.catalog, paid: shop.picks)
        made = tree
        run(.create) { [store] in try await store.create(tree) }
    }

    /// «Создать» / «Войти». Без сети — ещё две попытки, каждая сразу, как только появилась связь (не дольше 6 и 10 секунд);
    /// не вышло — «Нет связи. Проверь интернет» и «Повторить». Сервер отказал (нет ёлки, полна, подожди) — сразу его ответ
    private func run(_ step: Step, _ call: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        // вход по коду: клавиатура остаётся — при ошибке сразу исправить цифру; «Создать» её опускает
        busy = true; retry = nil; note = nil
        if step == .create { typing = false }
        turn += 1
        let mine = turn
        work = Task {
            defer { if turn == mine { work = nil } }
            for round in 0..<3 {
                do {
                    try await call()
                    if !Task.isCancelled { note = nil }
                    Haptics.ok()
                    return
                } catch {
                    // шторку закрыли или набирают другой код — больше не пробуем и ничего не показываем (stop уже всё убрал)
                    if Task.isCancelled { return }
                    let offline = FriendsEntryRule.retry(after: error as? FriendsError ?? .server)
                    if offline, round < 2 {
                        withAnimation(.easeOut(duration: 0.2)) { note = L("friends.offline") }
                        await FriendsOnline.wait(most: round == 0 ? 6 : 10)
                        if Task.isCancelled { return }
                        continue
                    }
                    busy = false
                    if offline {
                        Haptics.tap()
                        withAnimation(.easeOut(duration: 0.2)) { note = L("friends.nonet"); retry = step }
                    } else {
                        fail(error)
                    }
                    return
                }
            }
        }
    }

    /// прекратить попытки «Создать» / «Войти»; уже отправленный запрос сервер доводит до конца
    private func stop() {
        if let a = asking { a.cancel(); asking = nil; checking = false }
        guard let w = work else { return }
        w.cancel(); work = nil
        busy = false; note = nil
    }

    private func fail(_ e: Error) {
        let f = e as? FriendsError ?? .server
        Haptics.tap()
        // р10: цифры остаются — исправил одну, и проверка идёт снова
        withAnimation(.easeOut(duration: 0.2)) { note = f.text }
    }
}

/// Пять клеток кода. Поле одно и невидимое, поверх клеток: цифровая клавиатура, вставка долгим касанием, сообщение с кодом целиком тоже подходит
struct FriendsCodeCells: View {
    @Binding var code: String
    @Binding var typing: Bool
    @State private var raw = ""
    @FocusState private var focus: Bool

    var body: some View {
        ZStack {
            HStack(spacing: 8) {
                ForEach(0..<FriendsRules.codeLength, id: \.self) { i in cell(i) }
            }
            .accessibilityHidden(true)
            field
        }
        .contentShape(Rectangle())
        .onTapGesture { focus = true }
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: focus) { _, f in if typing != f { typing = f } }
        .onChange(of: typing) { _, t in if focus != t { focus = t } }
        .onChange(of: raw) { _, r in tidy(r) }
        .onChange(of: code) { _, c in if raw != c { raw = c } }
        .onAppear { raw = code }
    }

    /// само поле: текст и курсор прозрачные, видны только клетки
    private var field: some View {
        TextField("", text: $raw)
            .keyboardType(.numberPad)
            .autocorrectionDisabled()
            .focused($focus)
            .font(.system(size: 28))
            .foregroundStyle(Color.clear)
            .tint(Color.clear)
            .frame(width: 5 * 46 + 4 * 8, height: 56)
            .accessibilityLabel(L("friends.code"))
            .accessibilityValue(code)
            .accessibilityIdentifier("friends.cells")
    }

    private func tidy(_ r: String) {
        let c = FriendsCode.clean(r)
        if c != r { raw = c }
        if c != code { code = c }
    }

    private func cell(_ i: Int) -> some View {
        let digits = Array(code), on = focus && (i == digits.count || i == 4 && digits.count == 5)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Text(i < digits.count ? String(digits[i]) : "")
            .font(.system(size: 28, weight: .bold, design: .rounded)).foregroundStyle(.white)
            .frame(width: 46, height: 56)
            .background(shape.fill(Theme.main.key))
            .overlay(shape.strokeBorder(on ? Theme.pink : .white.opacity(0.18), lineWidth: on ? 2 : 1))
    }
}
