import Foundation

/// Порядок галереи. Наверху — со звёздочкой, в том порядке, как их отмечали; ниже — остальные, новые сверху
struct GalleryList: Codable, Equatable, Sendable {
    struct Photo: Codable, Equatable, Identifiable, Sendable {
        /// имя файла: «s/…» — ретро-снимок из приложения, иначе — снимок ёлки
        var id: String
        var star = false
        var isSample: Bool { id.hasPrefix("s/") }
        /// «t…» — ёлка, «p…» — своё фото
        var isTree: Bool { id.hasPrefix("t") }
    }
    private(set) var photos: [Photo] = []
    /// удалённые ретро-снимки больше не появляются
    private(set) var gone: [String] = []

    /// сколько пустых плиток показать: полные ряды по 3, экран заполнен, снизу всегда есть свободный ряд
    static func blanks(photos: Int, rows: Int) -> Int { max(max(1, rows) * 3, (photos / 3 + 1) * 3) - photos }

    private var firstPlain: Int { photos.firstIndex { !$0.star } ?? photos.count }

    /// ретро-снимки приложения: новых добавить в конец, пропавшие убрать
    mutating func sync(samples: [String]) {
        photos.removeAll { $0.isSample && !samples.contains($0.id) }
        for s in samples where !gone.contains(s) && !photos.contains(where: { $0.id == s }) { photos.append(Photo(id: s)) }
    }

    /// новый снимок — первым среди обычных
    mutating func add(_ id: String) { photos.insert(Photo(id: id), at: firstPlain) }

    /// двойное касание: поставили звезду — в конец звёздных; сняли — первым среди обычных
    mutating func toggle(_ id: String) {
        guard let i = photos.firstIndex(where: { $0.id == id }) else { return }
        var p = photos.remove(at: i)
        p.star.toggle()
        photos.insert(p, at: firstPlain)
    }

    mutating func remove(_ id: String) {
        guard let i = photos.firstIndex(where: { $0.id == id }) else { return }
        if photos[i].isSample { gone.append(id) }
        photos.remove(at: i)
    }
}

// Расчёты галереи и открытого снимка — без интерфейса, проверяются на Linux
extension GalleryList {
    /// номер из имени «t1765…» или «p1765…»; чужие файлы — nil
    static func stamp(_ id: String) -> Int? {
        guard id.hasPrefix("t") || id.hasPrefix("p") else { return nil }
        let n = id.dropFirst()
        guard (1...15).contains(n.count), n.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(n)
    }

    /// номер нового снимка: время в миллисекундах, но всегда больше прошлого
    static func stamp(now: Int, last: Int) -> Int { max(now, last + 1) }

    var lastStamp: Int { photos.compactMap { Self.stamp($0.id) }.max() ?? 0 }

    /// сверка с папкой: файла нет (восстановление телефона) — строка уходит; файл есть, а строки нет
    /// (приложение закрыли до записи списка, список испорчен) — снимок возвращается
    mutating func match(files: [String]) {
        let ids = Set(files.filter { $0.hasSuffix(".jpg") }.map { String($0.dropLast(4)) })
        photos.removeAll { !$0.isSample && !ids.contains($0.id) }
        let known = Set(photos.map(\.id))
        let lost = ids.subtracting(known).compactMap { i in Self.stamp(i).map { (n: $0, id: i) } }
        for l in lost.sorted(by: { $0.n < $1.n }) { add(l.id) }
    }

    /// какие снимки держать в памяти: открытый, следующий, предыдущий
    static func window(_ order: [String], around id: String) -> [String] {
        guard let i = order.firstIndex(of: id) else { return [] }
        return [i, i + 1, i - 1].filter(order.indices.contains).map { order[$0] }
    }

    /// кого показать после удаления: следующий, у последнего — предыдущий
    static func neighbour(of id: String, in order: [String]) -> String? {
        let w = window(order, around: id)
        return w.count > 1 ? w[1] : nil
    }

    /// большая сторона картинки в точках экрана, когда она вписана в окно; больше самой картинки не бывает
    static func side(width w: Int, height h: Int, box: CGSize, scale: CGFloat) -> Int {
        guard w > 0, h > 0 else { return max(1, Int((max(box.width, box.height) * scale).rounded(.up))) }
        let k = min(1, min(box.width / CGFloat(w), box.height / CGFloat(h)) * scale)
        return max(1, Int((CGFloat(max(w, h)) * k).rounded(.up)))
    }
}
