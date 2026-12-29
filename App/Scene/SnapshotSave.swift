import UIKit
import Photos

/// Готовая картинка — в Фото телефона
extension Snapshot {
    enum SaveResult { case saved, noAccess, failed }

    /// Только право добавлять: список фото приложение не видит
    static func save(_ file: URL) async -> SaveResult {
        guard let d = jpeg(file) else { return .failed }
        return await save(data: d)
    }

    /// ретро-снимки лежат в WebP — в Фото уходит обычный JPEG
    static func jpeg(_ file: URL) -> Data? {
        if file.pathExtension == "jpg" { return try? Data(contentsOf: file) }
        return UIImage(contentsOfFile: file.path)?.jpegData(compressionQuality: 0.97)
    }

    static func save(data: Data) async -> SaveResult { await keep(data) == nil ? (await allowed() ? .failed : .noAccess) : .saved }

    static func allowed() async -> Bool {
        let st = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return st == .authorized || st == .limited
    }

    /// записать в Фото; ответ — номер снимка в Фото
    static func keep(_ data: Data) async -> String? {
        guard await allowed() else { return nil }
        let box = IDBox()
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let r = PHAssetCreationRequest.forAsset()
                r.addResource(with: .photo, data: data, options: nil)
                box.id = r.placeholderForCreatedAsset?.localIdentifier ?? ""
            }
            return box.id
        } catch { return nil }
    }

    private final class IDBox: @unchecked Sendable { var id = "" }
}
