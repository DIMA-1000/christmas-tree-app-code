import SwiftUI

/// Украшение «в руке» правее верхушки. Пара — две картинки одна над другой, в пунктире та, что повиснет следующей
struct HandView: View {
    let entry: Catalog.Entry
    let kind: DecorKind
    let set: String
    let side: CGFloat
    let armed: Bool
    let part: Int

    var body: some View {
        if entry.parts != nil {
            let w = side * DecorLayout.pairPart
            VStack(spacing: 4) {
                ForEach(Array(entry.pieces.enumerated()), id: \.offset) { n, art in
                    ArtImage(path: ArtPath.item(kind, art, set: set), points: w, hold: true).frame(width: w, height: w).padding(4)
                        .overlay { if armed, n == part { Dashes() } }
                        .opacity(armed && n == part ? 1 : 0.45)
                }
            }
        } else {
            ArtImage(path: ArtPath.item(kind, entry.id, set: set), points: side, hold: true).frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: kind.hangs ? 0 : 16, style: .continuous))
                .padding(4)
                .overlay { if armed || !kind.hangs { Dashes() } }
        }
    }
}
