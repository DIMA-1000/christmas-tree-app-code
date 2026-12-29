import SwiftUI

/// Первый экран. Фон — четыре наряженные ёлки 2×2 (розовая, ретро с телефонами, ретро с дисками, классическая ретро),
/// поверх мягко идёт розовый снег. Посередине два стеклянных блока одной ширины (94% экрана) по золотому сечению:
/// большой «Украшаем с друзьями» (шестеро друзей вокруг ёлки) и в 1.618 раза ниже — «Украшаю сам» (девушка у ёлки)
struct StartScreen: View {
    let flow: MainFlow
    let solo: () -> Void
    @ObservedObject private var lang = Lang.shared
    @ObservedObject private var store = FriendsStore.shared

    var body: some View {
        let _ = lang.current.id
        GeometryReader { geo in
            let m = StartMetrics(size: geo.size, top: geo.safeAreaInsets.top, bottom: geo.safeAreaInsets.bottom)
            VStack(spacing: m.gap) {
                Spacer(minLength: 0).frame(height: m.above)
                friendsBlock(m)
                soloBlock(m)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, m.side)
            .frame(width: geo.size.width, height: geo.size.height)
            .background {
                let full = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
                ZStack {
                    StartCollage(size: full)
                    StartSnow(size: full)
                }
                .frame(width: full.width, height: full.height)
                .ignoresSafeArea()
            }
        }
        .environment(\.colorScheme, .dark)
    }

    /// большой блок: круглая картинка — шестеро друзей вокруг ёлки, рядом крупно «Украшаем с друзьями»
    private func friendsBlock(_ m: StartMetrics) -> some View {
        let sub = store.joined ? L(store.state?.phase == .finished ? "friends.see" : "friends.back") : L("start.friends.sub")
        let inner = m.big - m.rim * 2
        // картинка чуть уже высоты: друзья по краям целы, а заголовку остаётся своё место (не мельчит)
        let pic = min(inner * 0.94, m.content - 16 * m.k - m.friendsText).rounded()
        return StartGlassButton(id: "friends.title", height: m.big, rim: m.rim) {
            HStack(spacing: 0) {
                StartPicture(path: "start/friends", width: pic, height: inner, narrowest: 0.92)
                VStack(alignment: .leading, spacing: 6 * m.k) {
                    // заголовок не больше двух строк (владелец 23.12): длинный язык чуть уменьшается, но не мельчит
                    Text(L("start.friends"))
                        .font(.system(size: 27 * m.k, weight: .bold, design: .rounded))
                        .foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.68)
                    Text(sub)
                        .font(.system(size: 16 * m.k, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.pink).lineLimit(2).minimumScaleFactor(0.8)
                }
                .multilineTextAlignment(.leading)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                .padding(.leading, 6 * m.k).padding(.trailing, 10 * m.k)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } tap: { flow.openFriends() }
        // р8 (владелец 24.12): есть незаконченная ёлка — в углу блока красный ✕, удержание 2 секунды закрывает её
        .overlay(alignment: .topTrailing) {
            if store.unfinished {
                StartCloseKey(k: m.k, rim: m.rim, room: (m.content * 0.72).rounded()) { Task { await store.closeTree() } }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: store.unfinished)
    }

    /// малый блок (золотое сечение): девушка украшает ёлку одна, рядом «Украшаю сам»
    private func soloBlock(_ m: StartMetrics) -> some View {
        let h = m.small, inner = h - m.rim * 2
        // картинка 2:1; на высоких блоках обрезается по бокам (не уже 1.45:1 — девушка и ёлка целы), тексту своё место
        let pic = max(inner * 1.45, min(inner * 2, m.content - 18 * m.k - m.soloText)).rounded()
        return StartGlassButton(id: "start.solo", height: h, rim: m.rim) {
            HStack(spacing: 0) {
                StartPicture(path: "start/solo", width: pic, height: inner)
                Text(L("start.self"))
                    .font(.system(size: 23 * m.k, weight: .bold, design: .rounded))
                    .foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.7)
                    .multilineTextAlignment(.leading)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .padding(.leading, 8 * m.k).padding(.trailing, 10 * m.k)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } tap: { solo() }
    }
}

/// Размеры первого экрана (владелец 23.12, золотое сечение): блоки шириной 94% экрана, оба вместе — половина высоты экрана,
/// большой : малый = 1.618 (≈31% и ≈19%), ни один не меньше прежнего (сборка 50); центр пары — ровно середина экрана.
/// Доли — от всего экрана (вместе с часами и полоской «домой»), size — область без них
struct StartMetrics {
    let size: CGSize
    var top: CGFloat = 0
    var bottom: CGFloat = 0
    /// высота всего экрана
    var screen: CGFloat { size.height + top + bottom }
    /// крупность текста: SE ≈ 0.93, iPhone 17 Pro Max ≈ 1.06
    var k: CGFloat { min(1.08, max(0.9, size.width / 402)) }
    /// по 3% экрана с боков — блоки шириной 94%
    var side: CGFloat { (size.width * 0.03).rounded() }
    var gap: CGFloat { 12 * k }
    /// широкий прозрачный стеклянный край блоков (владелец 23.12)
    var rim: CGFloat { WideGlass.rim(size.width) }
    /// ширина тёмной середины блока (внутри края)
    var content: CGFloat { size.width - side * 2 - rim * 2 }
    /// место для заголовков рядом с картинками: на высоких блоках картинка не отнимает его у текста
    var friendsText: CGFloat { 140 * k }
    var soloText: CGFloat { 122 * k }
    /// большой блок: 0.5 × 0.618 экрана, не меньше прежнего
    var big: CGFloat { max((screen * 0.309).rounded(), oldBig) }
    /// малый блок: 0.5 × 0.382 экрана, не меньше прежнего
    var small: CGFloat { max((screen * 0.191).rounded(), oldSmall) }
    /// отступ сверху (от часов): центр пары блоков — на середине всего экрана
    var above: CGFloat { max(0, screen / 2 - top - (big + gap + small) / 2) }

    /// прежние высоты блоков (сборка 50) — нижняя граница
    private var oldBig: CGFloat { min((size.width - (size.width < 390 ? 28 : 36)) * 0.55, size.height * 0.34).rounded() }
    private var oldSmall: CGFloat { ((oldBig - rim * 2) / 2 + rim * 2).rounded() }
}

/// Картинка внутри блока: во всю высоту стекла, к тексту мягко тает.
/// narrowest — самая узкая обрезка (ширина : высота), при которой края рисунка целы; если место уже, картинка целиком
/// по ширине, а сверху и снизу её же размытое продолжение — без пустых полос
private struct StartPicture: View {
    let path: String
    let width: CGFloat
    let height: CGFloat
    var narrowest: CGFloat = 0
    @Environment(\.layoutDirection) private var dir

    var body: some View {
        let points = max(width, height)
        let crisp = narrowest > 0 ? min(height, (width / narrowest).rounded()) : height
        ZStack {
            if crisp < height {
                ArtImage(path: path, points: points, fill: true, stay: true)
                    .frame(width: width, height: height).clipped()
                    .blur(radius: 12, opaque: true)
                    .overlay(Color.black.opacity(0.12))
                ArtImage(path: path, points: points, fill: true, stay: true)
                    .frame(width: width, height: crisp).clipped()
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.07),
                                                 .init(color: .black, location: 0.93), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
            } else {
                ArtImage(path: path, points: points, fill: true, stay: true)
                    .frame(width: width, height: height).clipped()
            }
        }
        .frame(width: width, height: height)
        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                             startPoint: dir == .rightToLeft ? .trailing : .leading, endPoint: dir == .rightToLeft ? .leading : .trailing))
        .accessibilityHidden(true)
    }
}

/// Блок-кнопка из толстого стекла с широким прозрачным краем: нажатие и идентификатор — как у прежних кнопок первого экрана
private struct StartGlassButton<Content: View>: View {
    let id: String
    let height: CGFloat
    let rim: CGFloat
    @ViewBuilder let content: () -> Content
    let tap: () -> Void

    var body: some View {
        Button { Haptics.tap(); tap() } label: {
            WideGlassPane(rim: rim) { content() }
                .frame(maxWidth: .infinity).frame(height: height)
                .contentShape(RoundedRectangle(cornerRadius: WideGlass.radius, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }
}
