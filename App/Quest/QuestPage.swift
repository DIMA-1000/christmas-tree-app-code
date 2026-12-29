import SwiftUI
import UIKit

/// Окно снизу «Ретро-квест»: без заголовка, одна тонкая строка, 7 круглых значков в два ряда, сколько осталось. «‹» слева и свайп вправо — назад к шторке закрытых украшений.
/// Япония и Корея: пока нет подтверждённой отправки через LINE или KakaoTalk — тихая строка об этом
struct QuestPage: View {
    let theme: Theme
    let tall: (CGFloat) -> Void
    /// «‹»: назад к шторке закрытых украшений
    let back: () -> Void
    let close: () -> Void
    @ObservedObject private var quest = RetroQuest.shared
    @ObservedObject private var proof = ShareProof.shared
    @ObservedObject private var shop = Shop.shared

    var body: some View {
        let open = !shop.limited
        VStack(spacing: 10) {
            // одна тонкая строка, без заголовка; по бокам место под «‹»
            Text(open ? L("quest.done") : String(format: L("quest.send"), Int64(RetroQuest.need), Int64(RetroQuest.places.count))).font(.footnote).foregroundStyle(theme.ink.opacity(0.85)).padding(.horizontal, 40)
            // два ряда: 4 сверху, остальные под ними по центру
            VStack(spacing: 12) {
                HStack(spacing: 16) { ForEach(Array(RetroQuest.places.prefix(4)), id: \.self) { place($0) } }
                HStack(spacing: 16) { ForEach(Array(RetroQuest.places.dropFirst(4)), id: \.self) { place($0) } }
            }
            .padding(.vertical, 4)
            if !open {
                Text(String(format: L("quest.count"), Int64(quest.count), Int64(RetroQuest.need))).font(.caption.weight(.semibold)).foregroundStyle(theme.mark)
                if quest.asksProof { Text(L("quest.proof")).font(.caption).foregroundStyle(theme.soft) }
            }
        }
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 420).frame(maxWidth: .infinity)
        .padding(.horizontal, 22).padding(.top, 30).padding(.bottom, 14)
        .background { GeometryReader { g in Color.clear.onAppear { fit(g.size.height) }.onChange(of: g.size.height) { _, h in fit(h) } } }
        .overlay(alignment: .topLeading) {
            BackKey(id: "quest.back", action: back).padding(.top, 10).padding(.leading, 6)
        }
        // подтверждение LINE или KakaoTalk могло прийти, пока окно было закрыто
        .task { await quest.recheck(close: close) }
    }

    private func fit(_ h: CGFloat) {
        let screen = UIScreen.main.bounds.height
        tall(min(h, (screen * 2 / 3).rounded(.down) - (screen > 800 ? 34 : 0)))
    }

    /// значок сервиса в настоящих цветах; уже отправляли — зелёная галочка в углу
    private func place(_ id: String) -> some View {
        let sent = quest.sent(id)
        return Button { Haptics.tap(); quest.send(id, close: close) } label: {
            ArtImage(path: "ui/share/\(id)", points: 54, lane: .strip, hold: true)
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if sent {
                        ZStack {
                            Circle().fill(Color.white).frame(width: 17, height: 17)
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 19, weight: .bold)).foregroundStyle(Color(red: 0.2, green: 0.72, blue: 0.38))
                        }
                        .offset(x: 6, y: -6).transition(.opacity)
                    }
                }
                // идёт отправка: маленький индикатор на этом значке, остальные ждут
                .overlay { if quest.busy == id { ProgressView().tint(.white).padding(8).background(Circle().fill(.black.opacity(0.45))) } }
                .opacity(quest.busy != nil && quest.busy != id ? 0.5 : 1)
                .frame(minWidth: 56, minHeight: 56).contentShape(Rectangle())
        }
        .disabled(quest.busy != nil)
        .buttonStyle(PressStyle())
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: sent)
        .accessibilityLabel(RetroQuest.name(id)).accessibilityValue(sent ? "✓" : "")
        .accessibilityIdentifier("quest.\(id)")
    }
}
