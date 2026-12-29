import SwiftUI

/// Цвета окон и страниц. Главная — тёмная: белый текст на матовом тёмном стекле, сиреневый — главные кнопки и значки
struct Theme: Equatable {
    let key: Color
    let ink: Color
    let soft: Color
    /// заливка главных кнопок
    let accent: Color
    let onAccent: Color
    /// значки и выделенный текст
    let mark: Color
    let remove: Color
    /// подложка строк и плиток на стекле
    let plate: Color
    /// тонкие линии между строками
    let line: Color

    static let main = Theme(key: .white.opacity(0.12), ink: .white, soft: .white.opacity(0.66), accent: Color(hex: 0x7B55B4), onAccent: .white, mark: Color(hex: 0xC9B2F5), remove: Color(hex: 0xFF8A80),
                            plate: .white.opacity(0.08), line: .white.opacity(0.12))
    /// светлая — только страница ретро-даты с её металлической панелью
    static let light = Theme(key: .white, ink: Color(hex: 0x1C1C1E), soft: Color(hex: 0x5F6368), accent: Color(hex: 0x6B4580), onAccent: .white, mark: Color(hex: 0x6B4580), remove: Color(hex: 0xB3261E),
                             plate: .white.opacity(0.55), line: .black.opacity(0.07))

    /// сливовый — значки на кнопках
    static let plum = Color(red: 0.36, green: 0.20, blue: 0.44)
    /// тёмно-бежевый — контуры карточек и линия над кнопками
    static let beige = Color(red: 0.54, green: 0.47, blue: 0.39)
    /// розовая рамка ленты Тихой камеры
    static let pink = Color(red: 1.0, green: 0.42, blue: 0.68)
    static let deepPink = Color(red: 0.84, green: 0.36, blue: 0.66)
    static let lilac = Color(red: 0.72, green: 0.60, blue: 1.0)
    /// бледно-розовый замочек особенных ёлок: не спорит с самой ёлкой
    static let dusty = Color(red: 0.77, green: 0.59, blue: 0.64)
    /// радужный кант кнопок
    static let iris: AngularGradient = {
        let pk = Color(red: 0.969, green: 0.714, blue: 0.851), li = Color(red: 0.804, green: 0.722, blue: 0.961), mi = Color(red: 0.749, green: 0.929, blue: 0.890)
        return AngularGradient(colors: [pk, li, mi, pk], center: .center)
    }()
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}
