import SwiftUI
import UIKit

/// Комната до старта: QR и код крупно, «Поделиться» и «Отправить» (InviteKeys), кто уже зашёл, крупный таймер 5 минут. У создателя — «Начать сейчас» (с любым числом
/// друзей). Ёлку после создания не меняют (23.12, владелец: одна для всех, выбирают при создании).
/// Пока открыта, экран телефона не гаснет
struct FriendsRoom: View {
    let flow: MainFlow
    let state: FriendsState
    @ObservedObject private var store = FriendsStore.shared
    @State private var copied = false
    @State private var info = false
    @State private var note: String?
    @State private var busy = false
    /// QR крупно на чёрном экране (QRZoom)
    @State private var zoom = false

    private let theme = Theme.main

    var body: some View {
        // на iPhone SE комната целиком влезает в шторку на 2/3 экрана: QR меньше, значки двумя строками
        let screen = UIScreen.main.bounds.size, tight = screen.height <= 700, qr = min(tight ? 112 : 170, (screen.width - 44) * 0.42)
        // место справа от QR (шторка: не шире 420, по 22 с боков)
        let column = min(420, screen.width - 44) - qr - 16
        VStack(spacing: tight ? 9 : 12) {
            head
            HStack(spacing: 16) {
                // 23.12: касание → QR крупно на чёрном экране, без выезда снизу (своя плавная анимация в QRZoom)
                Button { Haptics.tap(); showZoom(true) } label: { FriendsQRCard(code: state.code, side: qr) }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(L("friends.qrZoom")).accessibilityIdentifier("friends.qr")
                    .fullScreenCover(isPresented: $zoom) { QRZoom(code: state.code, small: qr) { showZoom(false) } }
                VStack(spacing: 8) {
                    codeKey
                    // 23.12: «Поделиться» (меню iPhone) и сиреневая «Отправить» со значками мессенджеров → шторка мессенджеров
                    InviteKeys(code: state.code, width: column, tight: tight, screen: screen.width, theme: theme)
                }
                .frame(maxWidth: .infinity)
            }
            Text(note ?? L("friends.chat")).font(.system(size: 13, weight: .medium)).foregroundStyle(note == nil ? theme.soft : theme.remove)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            FriendsCrowd(members: state.members, me: state.me.no, rows: 2)
            foot
        }
        .overlay { if info { FriendsInfo { withAnimation(.easeOut(duration: 0.2)) { info = false } } } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; SceneLook.report() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: store.offline) { _, off in note = off ? L("friends.offline") : nil }
    }

    /// «i» и крупное время до старта: края одинаковой ширины, время ровно посередине
    private var head: some View {
        let tight = UIScreen.main.bounds.height <= 700
        return HStack(spacing: 6) {
            GlassKey(symbol: "info", label: "friends.how", dark: true, disc: 30) { withAnimation(.easeOut(duration: 0.2)) { info = true } }
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                Text(L("friends.starts")).font(.system(size: 13, weight: .medium)).foregroundStyle(theme.soft)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                FriendsTimer(store: store, size: tight ? 34 : 44, color: theme.ink, short: true)
            }
            .layoutPriority(1)
            .accessibilityElement(children: .combine)
            Color.clear.frame(width: 30, height: 30)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.leading, -4)
    }

    /// касание копирует код
    private var codeKey: some View {
        Button {
            UIPasteboard.general.string = state.code
            Haptics.ok()
            withAnimation(.easeOut(duration: 0.15)) { copied = true }
            Task { try? await Task.sleep(nanoseconds: 1_600_000_000); withAnimation(.easeOut(duration: 0.3)) { copied = false } }
        } label: {
            VStack(spacing: 0) {
                Text(L(copied ? "friends.copied" : "friends.key")).font(.system(size: 13, weight: .medium)).foregroundStyle(copied ? Theme.pink : theme.soft)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Text(FriendsCode.spaced(state.code)).font(.system(size: 38, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.6).environment(\.layoutDirection, .leftToRight)
            }
            .frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L("friends.key") + " " + state.code.map(String.init).joined(separator: " "))
        .accessibilityIdentifier("friends.codeKey")
    }

    /// «Выйти» · «12 из 30» · «Начать»: каждая по ширине своего текста
    private var foot: some View {
        HStack(spacing: 8) {
            FriendsLink(title: L("friends.leave")) { Task { await store.leave() } }
            Spacer(minLength: 0)
            Text(String(format: L("friends.count"), state.members.count, FriendsRules.most)).font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit().foregroundStyle(theme.ink).fixedSize()
            Spacer(minLength: 0)
            if state.owner {
                TextKey(title: L("friends.startNow"), filled: true, theme: theme) { act(extend: false) }
                    .fixedSize()
                    .disabled(busy).opacity(busy ? 0.4 : 1).accessibilityIdentifier("friends.start")
            }
        }
        .frame(minHeight: 44)
    }

    private func showZoom(_ on: Bool) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { zoom = on }
    }

    private func act(extend: Bool) {
        guard !busy else { return }
        busy = true
        Task {
            do {
                if extend { try await store.extend() } else { try await store.start() }
                note = nil
            } catch FriendsError.closed {
                // таймер успел раньше пальца — ёлка уже началась
            } catch {
                note = (error as? FriendsError ?? .server).text
            }
            busy = false
        }
    }
}

/// Коротко, как это устроено: плашка посередине, уходит от касания
private struct FriendsInfo: View {
    let close: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ZStack {
            Color.black.opacity(0.35)
            Text(L("friends.info")).font(.system(size: 15)).foregroundStyle(.white)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20).padding(.vertical, 16).frame(maxWidth: 320)
                .background { shape.fill(.ultraThinMaterial).overlay(shape.fill(Color(hex: 0x3A3148).opacity(0.78))) }
                .overlay(shape.strokeBorder(.white.opacity(0.28), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
                .padding(.horizontal, 8)
        }
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .transition(.opacity)
    }
}
