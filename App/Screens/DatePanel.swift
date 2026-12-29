import SwiftUI

/// Панель ретро-даты из Тихой камеры: DATE (сегодня, выключатель) · TIME (со временем) · своя дата; шесть цветов.
/// Выезжает снизу, стоит под окном — картинка и дата видны. Закрывается свайпом вниз и касанием мимо.
/// Здесь — движение панели, клавиатура и правила нажатий; сами кнопки рисует DatePanelKeys
struct DatePanel: View {
    let date: DateStamp
    let set: ((inout DateStamp) -> Void) -> Void
    let now: Date
    let size: CGSize
    let theme: Theme
    let close: () -> Void
    @State private var typing = false
    @State private var draft = ""
    @State private var lift: CGFloat = 0
    @State private var pull: CGFloat = 0
    @FocusState private var focus: Bool

    var body: some View {
        DatePanelKeys(date: date, now: now, draft: typing ? draft : nil, width: size.width, theme: theme, tap: { tap($0) }).equatable()
            .frame(width: size.width, height: size.height, alignment: .top)
            .background {
                TextField("", text: $draft).keyboardType(.numberPad).focused($focus).frame(width: 1, height: 1).opacity(0.01).accessibilityHidden(true)
            }
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous).fill(theme.key)
                    .shadow(color: .black.opacity(0.16), radius: 14, y: -3)
                    // при подъёме над клавиатурой снизу не открывается щель
                    .padding(.bottom, -400)
            }
            .contentShape(Rectangle())
            .onTapGesture { finishTyping() }
            .offset(y: pull - lift)
            .gesture(DragGesture(minimumDistance: 12)
                .onChanged { v in pull = max(0, v.translation.height) }
                .onEnded { v in
                    if v.translation.height > 50 || v.predictedEndTranslation.height > 140 { stopTyping() }
                    // панель возвращается на место: вниз убирается только клавиатура, страница с фото остаётся
                    withAnimation(.easeOut(duration: 0.2)) { pull = 0 }
                })
            .onChange(of: draft) { _, v in
                let d = String(v.filter(\.isNumber).prefix(6))
                if d != v { draft = d }
                if d.count == 6 { finishTyping() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
                guard let f = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                let h = max(0, UIScreen.main.bounds.height - f.minY)
                withAnimation(.easeOut(duration: 0.25)) { lift = typing ? h : 0 }
            }
            .onChange(of: focus) { _, on in if !on, typing { finishTyping() } }
            .accessibilityElement(children: .contain)
            .accessibilityAction(.escape) { close() }
    }

    private func tap(_ k: DatePanelKeys.Key) {
        switch k {
        case .today:
            stopTyping()
            set { if $0.on, $0.mode != .custom { $0.on = false } else { $0.on = true; $0.mode = .date } }
        case .time:
            stopTyping()
            set { if $0.on, $0.mode == .dateTime { $0.mode = .date } else { $0.on = true; $0.mode = .dateTime } }
        case .own:
            if typing || (date.on && date.mode == .custom) {
                stopTyping()
                set { $0.mode = .date }
            } else { draft = ""; typing = true; focus = true }
        case .color(let i): set { $0.color = i; $0.on = true }
        // вернуть дату как была: сегодня, оранжевая
        case .reset: stopTyping(); set { $0 = DateStamp() }
        }
    }

    private func stopTyping() { typing = false; draft = ""; focus = false }

    /// шесть цифр ГГ ММ ДД; неверно — остаётся как было
    private func finishTyping() {
        guard typing else { return }
        let d = DateStamp.parse(draft)
        stopTyping()
        if let d { Haptics.land(); set { $0.custom = d; $0.mode = .custom; $0.on = true } }
    }
}
