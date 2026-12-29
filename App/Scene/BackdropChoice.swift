import SwiftUI

/// 23.12 (владелец): фон за ёлкой есть всегда, сразу красивый (ретро-комната). Кнопка-подарок с цифрой листает фоны по кругу.
/// Один выбор на всё приложение: украшение одному, «С друзьями» (у каждого свой, на его телефоне) и показ после 3-2-1.
/// Хранится под тем же ключом, что фон показа, — показ и украшение всегда одинаковые
@MainActor
final class SceneBack: ObservableObject {
    static let shared = SceneBack()
    static let key = "show.back"

    @Published private(set) var id: String
    /// фон показа после 3-2-1 идёт следом
    weak var show: ShowBack?

    private init() {
        let last = UserDefaults.standard.string(forKey: Self.key) ?? ""
        id = Self.list.contains(last) ? last : Self.list[0]
        settle()
    }

    /// все фоны по кругу, без «без фона»
    static var list: [String] { Backdrop.all }

    /// без квеста или покупки — только открытые (как на показе)
    var open: [String] { Self.list.filter { !Shop.shared.limited || ShowBack.isFree($0) } }

    /// цифра на подарке: место фона среди открытых, с единицы
    var number: Int { (open.firstIndex(of: id) ?? 0) + 1 }

    /// следующий фон по кругу
    func next() {
        let all = open
        guard all.count > 1 else { return }
        let i = all.firstIndex(of: id) ?? -1
        set(all[(i + 1) % all.count])
    }

    func set(_ new: String) {
        guard Self.list.contains(new), new != id else { return }
        id = new
        UserDefaults.standard.set(new, forKey: Self.key)
        show?.follow(new)
    }

    /// покупка или квест изменились: закрытый фон больше не стоит; открылся сохранённый (покупка нашлась после запуска) — он снова на месте
    func settle() {
        let all = open, saved = UserDefaults.standard.string(forKey: Self.key) ?? ""
        let want = all.contains(saved) ? saved : (all.contains(id) ? id : (all.first ?? Self.list[0]))
        guard want != id else { return }
        id = want
        show?.follow(want)
    }

    /// «Удалить все данные»: снова ретро-комната
    func reset() {
        id = Self.list[0]
        UserDefaults.standard.removeObject(forKey: Self.key)
        show?.follow(id)
    }
}

/// Фон во весь экран за ёлкой: самый нижний слой экрана украшения (вместо ровного неба). У ёлки-фото фон свой — тогда ничего
struct SceneBackdrop: View {
    let size: CGSize
    /// ёлка-фото приносит свой фон
    var photo = false
    @ObservedObject private var back = SceneBack.shared
    @ObservedObject private var shop = Shop.shared

    var body: some View {
        ZStack {
            if !photo { BackView(id: back.id, size: size).transition(.opacity) }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false).accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.35), value: photo)
        .onChange(of: shop.limited) { _, _ in back.settle() }
    }
}

/// Фон главного экрана: у ёлки-фото свой фон (MainSky), у остальных — выбранный подарком
struct MainBackdrop: View {
    @ObservedObject var model: EditorModel
    let size: CGSize

    var body: some View { SceneBackdrop(size: size, photo: model.catalog.shape(model.tree).photo != nil) }
}
