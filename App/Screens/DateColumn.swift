import SwiftUI

/// Один столбик панели даты: табло с цифрами и рычажок под ним
struct DateColumn: View, Equatable {
    let panel: String
    let lever: String
    let text: String
    let on: Bool
    let label: String
    let color: Int
    let width: CGFloat
    let action: () -> Void

    static func == (a: DateColumn, b: DateColumn) -> Bool {
        a.panel == b.panel && a.lever == b.lever && a.text == b.text && a.on == b.on && a.label == b.label && a.color == b.color && a.width == b.width
    }

    var body: some View {
        let w = width, ph = w * 560 / 1184, sw = w * 0.6, sh = sw * 623 / 1138
        Button { Haptics.tap(); action() } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topLeading) {
                    ArtImage(path: panel, points: w).frame(width: w, height: ph)
                    Image(uiImage: DateDigits.image(text, h: 48, color: color)).resizable().scaledToFit()
                        .frame(width: w * 0.66, height: ph * 0.36)
                        .opacity(on ? 1 : 0.38)
                        .offset(x: w * 0.175, y: ph * 0.365)
                }
                ArtImage(path: lever + (on ? "_on" : "_off"), points: sw).frame(width: sw, height: sh)
            }
            .frame(width: w).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label).accessibilityValue(text).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Квадратик цвета даты; выбранный — в рамке
struct DateColorKey: View, Equatable {
    let index: Int
    let on: Bool
    let ink: Color
    let action: () -> Void

    static func == (a: DateColorKey, b: DateColorKey) -> Bool { a.index == b.index && a.on == b.on && a.ink == b.ink }

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(DateDigits.swatch(index))
                .frame(width: 26, height: 26)
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(ink.opacity(0.18), lineWidth: 1))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ink, lineWidth: on ? 2 : 0).padding(-4))
                .frame(width: 44, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(L("date.color")) \(index + 1)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
