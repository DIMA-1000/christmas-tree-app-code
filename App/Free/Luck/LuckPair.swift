import SwiftUI

/// Совместимость пары: два знака, процент кольцом, четыре полоски
struct LuckPair: View {
    let match: Luck.Match

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                sign(match.a, L("luck.you"))
                Image(systemName: "heart.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(FreeInk.rose)
                sign(match.b, L("luck.partner"))
            }
            ring
            Text(L("luck.tier.\(match.tier)")).font(FreeInk.font(17)).foregroundStyle(FreeInk.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 7) {
                LuckBar(title: L("luck.feel"), value: match.bars[0])
                LuckBar(title: L("luck.talk"), value: match.bars[1])
                LuckBar(title: L("luck.trust"), value: match.bars[2])
                LuckBar(title: L("luck.fire"), value: match.bars[3])
            }
        }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.7), lineWidth: 10)
            Circle().trim(from: 0, to: CGFloat(match.percent) / 100)
                .stroke(LinearGradient(colors: [FreeInk.rose, FreeInk.wine], startPoint: .top, endPoint: .bottom), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(match.percent)%").font(FreeInk.font(28, .heavy)).foregroundStyle(FreeInk.wine)
        }
        .frame(width: 116, height: 116)
    }

    private func sign(_ s: Int, _ who: String) -> some View {
        VStack(spacing: 2) {
            Text(Luck.glyphs[s]).font(.system(size: 28)).foregroundStyle(FreeInk.wine).frame(width: 48, height: 48).background(Circle().fill(.white.opacity(0.65)))
            Text(who).font(FreeInk.font(13, .semibold)).foregroundStyle(FreeInk.text.opacity(0.7)).lineLimit(1)
            Text(L("luck.sign.\(s)")).font(FreeInk.font(15, .heavy)).foregroundStyle(FreeInk.title).lineLimit(2).minimumScaleFactor(0.87).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}
