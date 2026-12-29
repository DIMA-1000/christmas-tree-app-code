import SwiftUI
import UIKit

/// Квест пройден: салют из Тихой камеры (три картинки по очереди с лёгкой цветной вспышкой) и надпись посередине.
/// Уходит от касания или сам через 5 секунд. «Уменьшить движение» — без вспышек, одна картинка мягко проявляется
struct QuestParty: View {
    let close: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            Salute().ignoresSafeArea()
            VStack(spacing: 7) {
                Image(systemName: "sparkles").font(.system(size: 30, weight: .semibold)).foregroundStyle(Theme.lilac)
                Text(Self.balanced(L("quest.open"))).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 22).padding(.vertical, 18).frame(maxWidth: 320)
            .background { shape.fill(.ultraThinMaterial).overlay(shape.fill(Color(hex: 0x3A3148).opacity(0.72))) }
            .overlay(shape.strokeBorder(.white.opacity(0.28), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
            .padding(.horizontal, 30)
        }
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("quest.party")
        .task {
            #if DEBUG
            // автотест со снимками: салют стоит, пока его не сняли
            if ProcessInfo.processInfo.arguments.contains("-questparty") { return }
            #endif
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !Task.isCancelled { close() }
        }
        .transition(.opacity)
    }

    /// японский и китайский пишутся без пробелов, и строка рвётся посреди слова («モ/ール»).
    /// Перенос — после запятой, ближе всего к середине: две ровные строки
    static func balanced(_ s: String) -> String {
        guard s.count > 14, !s.contains(" "), !s.contains("\n") else { return s }
        let chars = Array(s), mid = chars.count / 2
        let marks: Set<Character> = ["、", "，", "。"]
        let cuts = chars.indices.filter { marks.contains(chars[$0]) && $0 < chars.count - 3 && $0 > 2 }
        guard let i = cuts.min(by: { abs($0 + 1 - mid) < abs($1 + 1 - mid) }) else { return s }
        return String(chars[...i]) + "\n" + String(chars[(i + 1)...])
    }
}

/// Салют Тихой камеры: картинки salute/fw_a, fw_b, fw_c вспыхивают по очереди (не чаще 3 раз в секунду) и тают
private struct Salute: View {
    private static let names = ["salute/fw_a", "salute/fw_b", "salute/fw_c"]
    private static let tints: [Color] = [
        Color(red: 1.0, green: 0.82, blue: 0.38), Color(red: 1.0, green: 0.55, blue: 0.72),
        Color(red: 0.62, green: 0.80, blue: 1.0), Color.white, Color(red: 0.80, green: 0.62, blue: 1.0)]
    private static let gaps: [Double] = [0.46, 0.42, 0.55, 0.44]

    @State private var pics: [Double] = [0, 0, 0]
    @State private var scale: [CGFloat] = [0.94, 0.94, 0.94]
    @State private var flash: Double = 0
    @State private var flashColor: Color = .clear
    @State private var run: Task<Void, Never>?

    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        GeometryReader { g in
            ZStack {
                flashColor.opacity(flash)
                ForEach(0..<3, id: \.self) { i in
                    ArtImage(path: Self.names[i], points: max(g.size.width, g.size.height), fill: true, lane: .scene, stay: true)
                        .frame(width: g.size.width, height: g.size.height).clipped()
                        .scaleEffect(scale[i]).opacity(pics[i])
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear { start() }
        .onDisappear { run?.cancel() }
    }

    private func start() {
        if calm {
            withAnimation(.easeInOut(duration: 1.4)) { pics = [0, 0.9, 0]; scale = [1, 1, 1] }
            return
        }
        run = Task { @MainActor in
            var n = 0
            while !Task.isCancelled {
                fire(n)
                let gap = Self.gaps[n % Self.gaps.count]
                n += 1
                try? await Task.sleep(nanoseconds: UInt64(gap * 1_000_000_000))
            }
        }
    }

    @MainActor private func fire(_ n: Int) {
        let k = n % 3
        // без анимации: вспышка появляется сразу
        flashColor = Self.tints[n % Self.tints.count]
        flash = 0.3
        pics[k] = 1
        scale[k] = 0.93
        withAnimation(.easeOut(duration: 0.3)) { flash = 0 }
        withAnimation(.easeOut(duration: 0.9)) { scale[k] = 1.0 }
        withAnimation(.easeIn(duration: 1.3).delay(0.2)) { pics[k] = 0 }
    }
}
