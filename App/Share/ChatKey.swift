import SwiftUI

/// 24.12 (владелец): «Отправить» без слова — сиреневая капсула с официальными значками мессенджеров по стране (InviteSend.button:
/// Япония — LINE первым, Корея — KakaoTalk первым, остальные — WhatsApp…), как на кнопке приглашения в комнате.
/// Значков столько, сколько влезает в room (от 3 до 5; размеры — ChatSize). Ждёт ролик — по краю бежит розовая полоска
struct ChatKey: View {
    /// высота капсулы (как кружки рядом)
    let disc: CGFloat
    /// сколько места по ширине
    let room: CGFloat
    var wait: Double?
    let action: () -> Void

    static func width(_ n: Int, disc: CGFloat) -> CGFloat { ChatSize.width(n, disc: disc) }

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Self.face(ChatSize.count(InviteSend.button.count, room: room, disc: disc), disc: disc, wait: wait)
                .frame(height: max(44, disc + 6))
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("finale.send"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("finale.send")
    }
}

extension ChatKey {
    /// сама капсула — и для окна «i»
    static func face(_ n: Int, disc: CGFloat, wait: Double? = nil) -> some View {
        let shape = Capsule(), n = max(1, min(n, InviteSend.button.count))
        return ChatIcons(ids: Array(InviteSend.button.prefix(n)), icon: ChatSize.icon(disc), gap: ChatSize.gap)
            .opacity(wait == nil ? 1 : 0.55)
            .frame(width: width(n, disc: disc), height: disc)
            .background(shape.fill(Theme.main.accent))
            .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.8))
            .overlay { if let wait { WaitRing(progress: wait, line: 2.5) } }
            .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
    }
}

/// значки мессенджеров в ряд (кнопка приглашения в комнате и ChatKey)
struct ChatIcons: View {
    let ids: [String]
    let icon: CGFloat
    let gap: CGFloat

    var body: some View {
        HStack(spacing: gap) {
            ForEach(ids, id: \.self) { id in
                ArtImage(path: "ui/share/\(id)", points: icon, lane: .strip, hold: true)
                    .frame(width: icon, height: icon)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// стеклянный кружок со значком iPhone (квадрат со стрелкой вверх — «Поделиться», вниз — «Сохранить»), без слова;
/// ждёт ролик — розовое кольцо по краю
struct IconKey: View {
    let symbol: String
    let label: String
    let id: String
    let disc: CGFloat
    var wait: Double?
    let action: () -> Void

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: symbol)
                .font(.system(size: disc * 0.42, weight: .semibold))
                .foregroundStyle(.white)
                // стрелка чуть выше середины квадрата — как в меню iPhone
                .offset(y: -disc * 0.03)
                .opacity(wait == nil ? 1 : 0.55)
                .frame(width: disc, height: disc)
                .glassDisc(dark: true, flat: true)
                .overlay { if let wait { WaitRing(progress: wait, line: 2.5) } }
                .frame(width: max(44, disc + 6), height: max(44, disc + 6))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L(label))
        .accessibilityIdentifier(id)
    }
}

/// ролик ещё собирается: розовая полоска по краю кнопки (капсула; у кружка — кольцо)
struct WaitRing: View {
    let progress: Double
    let line: CGFloat

    var body: some View {
        Capsule().trim(from: 0, to: max(0.04, min(1, progress)))
            .stroke(Theme.pink, style: StrokeStyle(lineWidth: line, lineCap: .round))
            .padding(line / 2)
            .animation(.linear(duration: 0.2), value: progress)
            .accessibilityHidden(true)
    }
}

extension View {
    /// шторка со всеми мессенджерами (та же, что у приглашения: InviteSheet), нажатие отдаёт мессенджер в pick
    func chatSheet(_ open: Binding<Bool>, under: UIImage?, tight: Bool, screen: CGFloat, pick: @escaping (String) -> Void) -> some View {
        sheet(isPresented: open) {
            InviteSheet(code: "", tight: tight, close: { open.wrappedValue = false }, pick: pick)
                .bottomSheet([.height(InviteSheet.tall(tight: tight, screen: under?.size.width ?? screen))], under: under, wide: true) { open.wrappedValue = false }
        }
    }
}
