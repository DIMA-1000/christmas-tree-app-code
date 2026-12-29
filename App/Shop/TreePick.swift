import SwiftUI
import UIKit

/// р6 (владелец 23.12): купившему перед созданием ёлки «С друзьями» — страница «Выберите ёлку». Ёлки листаются влево и вправо
/// (зелёная, белая, розовая, …), под ёлкой точки и компактная «Создать ёлку». После создания ёлку не меняют — она одна для всех.
/// Сверху одна тонкая строка, «‹» слева вверху; закрывается «‹» и свайпом вниз
struct TreePick: View {
    let trees: [String]
    let catalog: Catalog
    let pick: (String) -> Void
    let back: () -> Void
    @State private var current: String

    init(trees: [String], catalog: Catalog, pick: @escaping (String) -> Void, back: @escaping () -> Void) {
        self.trees = trees; self.catalog = catalog; self.pick = pick; self.back = back
        _current = State(initialValue: trees.first ?? FriendsTrees.basic)
    }

    var body: some View {
        GeometryReader { g in
            let h = g.size.height, treeH = (h * (h < 700 ? 0.6 : 0.64)).rounded()
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(hex: 0x2A2436), Color(hex: 0x141218)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                VStack(spacing: 0) {
                    Text(L("pick.title")).font(.system(size: 16, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(height: BackKey.disc).padding(.horizontal, BackKey.disc + 24)
                    TabView(selection: $current) {
                        ForEach(trees, id: \.self) { id in
                            TreeThumb(id: id, photo: catalog.shape(id).photo != nil, width: treeH * 0.66, height: treeH, hold: true)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .tag(id)
                                .accessibilityLabel(L("tree.tile") + " \((trees.firstIndex(of: id) ?? 0) + 1)")
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(height: treeH + 24)
                    dots.padding(.top, 10)
                    Spacer(minLength: 12)
                    TextKey(title: L("friends.create"), filled: true, theme: .main) { pick(current) }
                        .accessibilityIdentifier("pick.create")
                    Spacer(minLength: 18)
                }
                .frame(maxWidth: .infinity)
                BackKey(id: "pick.back", action: back).padding(.leading, 12)
            }
        }
        .preferredColorScheme(.dark)
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { v in
            // свайп вниз — назад (вбок листаются ёлки)
            if v.translation.height > 110, abs(v.translation.width) < 60 { back() }
        })
    }

    /// какая ёлка из скольких
    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(trees, id: \.self) { id in
                Circle().fill(id == current ? Theme.pink : .white.opacity(0.35)).frame(width: 7, height: 7)
            }
        }
        .animation(.easeOut(duration: 0.2), value: current)
        .accessibilityHidden(true)
    }
}
