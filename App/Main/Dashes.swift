import SwiftUI

/// Пунктир: белый с тонкой розовой тенью — виден и на ёлке, и на светлом фоне
struct Dashes: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        ZStack {
            shape.strokeBorder(Theme.deepPink, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [6, 5]))
            shape.strokeBorder(.white, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [6, 5]))
        }
        .shadow(color: .black.opacity(0.25), radius: 1.5)
    }
}
