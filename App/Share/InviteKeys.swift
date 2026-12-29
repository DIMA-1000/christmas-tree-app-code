import SwiftUI
import UIKit

/// 23.12 (владелец): отправка приглашения в комнате ёлки с друзьями — в ряд две кнопки.
/// Слева — обычный значок iPhone «Поделиться» (квадрат со стрелкой, белый на тёмном стекле, крупный) → меню iPhone.
/// Справа — главная сиреневая кнопка чуть выше и шире: 5 маленьких официальных значков мессенджеров по стране (InviteSend.button)
/// и «Отправить» → снизу стеклянная шторка со всеми мессенджерами (InviteSheet).
/// width — сколько места у ряда: значки на кнопке подстраиваются, чтобы ряд влез и на iPhone SE; tight — iPhone SE (чуть меньше);
/// screen — ширина экрана (широкая окантовка шторки)
struct InviteKeys: View {
    let code: String
    let width: CGFloat
    let tight: Bool
    let screen: CGFloat
    let theme: Theme
    @State private var open = false
    @State private var under: UIImage?
    /// кружок «Поделиться»
    private var disc: CGFloat { tight ? 44 : 50 }
    private static let gap: CGFloat = 6
    private var iconGap: CGFloat { tight ? 2 : 3 }
    private var pad: CGFloat { tight ? 6 : 11 }
    /// значок на кнопке: сколько влезает, от 15 до 22 точек
    private var icon: CGFloat {
        let n = CGFloat(max(1, InviteSend.button.count))
        let room = width - disc - Self.gap - pad * 2 - iconGap * (n - 1)
        return min(22, max(15, (room / n).rounded(.down)))
    }

    var body: some View {
        HStack(spacing: Self.gap) {
            shareKey
            sendKey
        }
        .fixedSize()
        .sheet(isPresented: $open) {
            InviteSheet(code: code, tight: tight) { open = false }
                .bottomSheet([.height(InviteSheet.tall(tight: tight, screen: under?.size.width ?? screen))], under: under, wide: true) { open = false }
        }
    }

    /// меню iPhone «Поделиться»
    private var shareKey: some View {
        Button { Haptics.tap(); InviteSend.system(code) } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: disc * 0.42, weight: .semibold))
                .foregroundStyle(.white)
                // стрелка чуть выше середины квадрата — как в меню iPhone
                .offset(y: -disc * 0.03)
                .frame(width: disc, height: disc)
                .glassDisc(dark: true, flat: false)
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L("share.more"))
        .accessibilityIdentifier("friends.shareMenu")
    }

    /// снимок всего окна вместе с шторкой комнаты: шторка мессенджеров открывается поверх неё, и сквозь окантовку видна комната и ёлка.
    /// UnderSheet.take снимает только верхнюю страницу (здесь — саму шторку комнаты, не во весь экран): окантовка съехала бы
    private static func shot() -> UIImage? {
        guard let w = TopController.find()?.view.window, w.bounds.width > 0 else { return UnderSheet.take() }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 2
        f.opaque = true
        f.preferredRange = .standard
        var ok = false
        let i = UIGraphicsImageRenderer(size: w.bounds.size, format: f).image { _ in ok = w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) }
        return ok ? i : UnderSheet.take()
    }

    /// сиреневая: значки мессенджеров и «Отправить»
    private var sendKey: some View {
        let shape = RoundedRectangle(cornerRadius: tight ? 17 : 20, style: .continuous)
        return Button {
            Haptics.tap()
            under = Self.shot()
            open = true
        } label: {
            VStack(spacing: tight ? 3 : 4) {
                ChatIcons(ids: InviteSend.button, icon: icon, gap: iconGap)
                Text(L("send")).font(.subheadline.weight(.semibold)).foregroundStyle(theme.onAccent)
                    .lineLimit(1).minimumScaleFactor(0.87)
            }
            .padding(.horizontal, pad).padding(.vertical, tight ? 6 : 8)
            .frame(minHeight: disc + (tight ? 6 : 8))
            .background(shape.fill(theme.accent))
            .overlay(shape.strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
            .contentShape(shape)
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("send"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("friends.send")
    }
}

/// Шторка снизу со всеми мессенджерами: без заголовка, значки двумя рядами по 4 с названием под каждым.
/// Установленные — ярко, остальные приглушены (нажатие — меню iPhone «Поделиться»). Широкая стеклянная окантовка — WideGlass (агент start)
struct InviteSheet: View {
    let code: String
    let tight: Bool
    let close: () -> Void
    /// 24.12: картинка или ролик (ChatKey) — нажатый мессенджер уходит сюда (MediaSend); строки «скопировано» и ожидания нет
    var pick: ((String) -> Void)?
    @ObservedObject private var send = InviteSend.shared
    @ObservedObject private var lang = Lang.shared

    private static func side(_ tight: Bool) -> CGFloat { tight ? 52 : 60 }
    private static func nameSize(_ tight: Bool) -> CGFloat { tight ? 13 : 14 }

    /// высота шторки: два ряда значков с названиями, строка «скопировано» и отступы широкой окантовки (WideGlass.sheetExtra)
    static func tall(tight: Bool, screen: CGFloat) -> CGFloat {
        let rows = (CGFloat(InviteSend.sheet.count) / 4).rounded(.up)
        let content = rows * (side(tight) + 8 + nameSize(tight) * 1.3 + 6) + (rows - 1) * 12 + 30
        let safe = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first?.safeAreaInsets.bottom ?? 0
        return (content + WideGlass.sheetExtra(width: screen, safe: safe) + 12).rounded(.up)
    }

    var body: some View {
        let list = InviteSend.sheet
        VStack(spacing: 12) {
            row(Array(list.prefix(4)))
            if list.count > 4 { row(Array(list.dropFirst(4))) }
            // Instagram, TikTok, Facebook: приглашение скопировано, сейчас откроется мессенджер
            Text(L("share.pasted")).font(.footnote.weight(.semibold)).foregroundStyle(Theme.pink)
                .lineLimit(1).minimumScaleFactor(0.9)
                .opacity(send.pasted && pick == nil ? 1 : 0)
                .accessibilityHidden(!send.pasted || pick != nil)
        }
        .padding(.top, 8)
        .frame(maxWidth: 420).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.layoutDirection, lang.current.rightToLeft ? .rightToLeft : .leftToRight)
    }

    private func row(_ ids: [String]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(ids, id: \.self) { place($0).frame(maxWidth: .infinity) }
            // неполный ряд — значки стоят под верхними, а не растягиваются
            ForEach(0..<max(0, 4 - ids.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
        }
    }

    private func place(_ id: String) -> some View {
        let on = InviteSend.installed(id), side = Self.side(tight)
        let busy = pick == nil ? send.busy : nil
        return Button {
            Haptics.tap()
            if let pick { pick(id) } else { send.send(id, code: code) }
        } label: {
            VStack(spacing: 8) {
                logo(id, side: side)
                    .overlay { if busy == id { ProgressView().tint(.white).padding(8).background(Circle().fill(.black.opacity(0.45))) } }
                Text(InviteSend.name(id)).font(.system(size: Self.nameSize(tight), weight: .medium)).foregroundStyle(.white.opacity(on ? 0.92 : 0.5))
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            // нет на телефоне — приглушён
            .opacity(on ? 1 : 0.4)
            .saturation(on ? 1 : 0.35)
            .opacity(busy != nil && busy != id ? 0.5 : 1)
            .frame(minWidth: 64, minHeight: 64).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(busy != nil)
        .accessibilityLabel(InviteSend.name(id))
        .accessibilityIdentifier("invite.\(id)")
    }

    /// официальный значок; Сообщения — системный символ Apple для приложения «Сообщения» (SF Symbols разрешает его только для этого),
    /// зелёный, без подделки значка приложения Apple
    @ViewBuilder private func logo(_ id: String, side: CGFloat) -> some View {
        if id == "messages" {
            Image(systemName: "message.fill").font(.system(size: side * 0.7, weight: .regular)).foregroundStyle(Color(hex: 0x34C759))
                .frame(width: side, height: side)
        } else {
            ArtImage(path: "ui/share/\(id)", points: side, lane: .strip, hold: true).frame(width: side, height: side)
        }
    }
}
