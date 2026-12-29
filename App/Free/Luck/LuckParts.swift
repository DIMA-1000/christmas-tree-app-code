import SwiftUI

/// Строка со звёздами: любовь, работа, деньги
struct LuckStars: View {
    let icon: String
    let title: String
    let count: Int
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(FreeInk.rose).frame(width: 22)
            Text(title).font(FreeInk.font(15)).foregroundStyle(FreeInk.text).lineLimit(1)
            Spacer(minLength: 6)
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    Image(systemName: i < count ? "heart.fill" : "heart").font(.system(size: 15, weight: .bold))
                        .foregroundStyle(i < count ? Color(red: 1.0, green: 0.74, blue: 0.2) : FreeInk.text.opacity(0.25))
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(count) / 5")
        }
        .padding(.horizontal, 12).padding(.vertical, 7).background(.white.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Плашка с подписью: число дня, цвет дня
struct LuckChip<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(FreeInk.font(13, .semibold)).foregroundStyle(FreeInk.text.opacity(0.7)).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            content
        }
        .padding(.vertical, 8).padding(.horizontal, 6).frame(maxWidth: .infinity).background(.white.opacity(0.5), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Полоска пары: чувства, общение, доверие, страсть
struct LuckBar: View {
    let title: String
    let value: Int
    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(FreeInk.font(15)).foregroundStyle(FreeInk.text).lineLimit(1).frame(minWidth: 84, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.6))
                    Capsule().fill(LinearGradient(colors: [FreeInk.rose.opacity(0.8), FreeInk.wine], startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width * CGFloat(value) / 100)
                }
            }
            .frame(height: 10)
            Text("\(value)").font(FreeInk.font(15, .heavy)).foregroundStyle(FreeInk.wine).frame(width: 34, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
