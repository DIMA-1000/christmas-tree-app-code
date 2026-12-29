import SwiftUI

/// Свайп от левого края вправо = «назад» на всех внутренних экранах
extension View {
    func edgeBack(_ back: @escaping () -> Void) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 20, coordinateSpace: .global).onEnded { v in
            if v.startLocation.x < 28, v.translation.width > 70, abs(v.translation.height) < 70 { back() }
        })
    }
}
