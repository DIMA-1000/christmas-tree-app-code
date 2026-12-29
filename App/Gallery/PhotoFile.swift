import UIKit
import ImageIO

/// Снимок из файла ровно такого размера, какой нужен на экране: ни точкой больше
enum PhotoFile {
    static func fit(_ u: URL, box: CGSize, scale: CGFloat = 1) -> UIImage? {
        guard let s = CGImageSourceCreateWithURL(u as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any]
        var w = p?[kCGImagePropertyPixelWidth] as? Int ?? 0, h = p?[kCGImagePropertyPixelHeight] as? Int ?? 0
        // снимок записан боком
        if (p?[kCGImagePropertyOrientation] as? Int ?? 1) > 4 { swap(&w, &h) }
        let side = GalleryList.side(width: w, height: h, box: box, scale: scale)
        let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                  kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: side]
        return CGImageSourceCreateThumbnailAtIndex(s, 0, o as CFDictionary).map { UIImage(cgImage: $0) }
    }
}

/// Крупные снимки разбираются по одному: память не скачет
actor PhotoLane {
    static let shared = PhotoLane()
    func load(_ u: URL, box: CGSize, scale: CGFloat) -> UIImage? { autoreleasepool { PhotoFile.fit(u, box: box, scale: scale) } }
}
