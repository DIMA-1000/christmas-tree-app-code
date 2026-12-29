import UIKit
import AVFoundation

/// Ролик пишется кадр за кадром (AVAssetWriter): все кадры в памяти не лежат. 1080×1920, 30 кадров в секунду, H.264, без звука:
/// ролик «С друзьями» — 18 секунд (FriendsFilmScene), ролик-открытка для YouTube Shorts — FriendCardFilm.
/// Отмена задачи — файл удаляется, ответ CancellationError
enum FriendsFilmWriter {
    enum Failure: Error { case render, writer }

    /// флажок отмены, который видит поток записи
    final class Stop: @unchecked Sendable {
        private let lock = NSLock()
        private var on = false
        var isOn: Bool { lock.lock(); defer { lock.unlock() }; return on }
        func set() { lock.lock(); on = true; lock.unlock() }
    }

    /// р8: очередь, на которой пишется ролик. р10 (владелец 24.12): обычная скорость — ролик пишется с обычным приоритетом сразу с открытия финала; нажали «Поделиться»/«Сохранить» раньше, чем готово, — hurry(): в ту же последовательную очередь
    /// уходит пустая задача с высоким приоритетом, и система поднимает приоритет уже идущей записи (та же сборка, не вторая)
    final class Pace: @unchecked Sendable {
        let queue = DispatchQueue(label: "friends.film", qos: .default)
        private let lock = NSLock()
        private var fast = false
        func hurry() {
            lock.lock()
            let first = !fast
            fast = true
            lock.unlock()
            if first { queue.async(qos: .userInitiated, flags: .enforceQoS) {} }
        }
    }

    /// файл ролика во временной папке отправки (ShareFile): забытый убирается при следующем запуске
    static func make(_ plan: FriendsFilmPlan, pace: Pace = Pace(), progress: @escaping @MainActor @Sendable (Double) -> Void) async throws -> URL {
        try await make(name: "tree.mp4", frames: FriendsReel.frames, pace: pace, progress: progress) { FriendsFilmScene(plan) }
    }

    /// любой ролик: scene собирается уже в фоне
    static func make(name: String, frames: Int, pace: Pace = Pace(), progress: @escaping @MainActor @Sendable (Double) -> Void,
                     scene: @escaping @Sendable () -> FilmFrames?) async throws -> URL {
        let stop = Stop()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (done: CheckedContinuation<URL, Error>) in
                // обычный приоритет: ролик готовится, пока смотрят финал (ждут — pace.hurry() поднимает ещё выше)
                pace.queue.async {
                    do { done.resume(returning: try write(name, frames: frames, scene: scene, stop: stop, progress: progress)) } catch { done.resume(throwing: error) }
                }
            }
        } onCancel: {
            stop.set()
        }
    }

    private static func why(_ stop: Stop) -> Error {
        if stop.isOn { return CancellationError() }
        return Failure.writer
    }

    private static func write(_ name: String, frames: Int, scene make: () -> FilmFrames?, stop: Stop,
                              progress: @escaping @MainActor @Sendable (Double) -> Void) throws -> URL {
        guard let scene = autoreleasepool(invoking: { make() }) else { throw Failure.render }
        if stop.isOn { throw CancellationError() }
        guard let url = ShareFile.put(Data(), name) else { throw Failure.writer }
        // писатель создаёт файл сам
        try? FileManager.default.removeItem(at: url)
        let W = FriendsFilmScene.width, H = FriendsFilmScene.height, fps = FriendsReel.fps
        let writer: AVAssetWriter
        do { writer = try AVAssetWriter(outputURL: url, fileType: .mp4) } catch { ShareFile.remove(url); throw Failure.writer }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: W,
            AVVideoHeightKey: H,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 8_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoExpectedSourceFrameRateKey: fps,
                AVVideoMaxKeyFrameIntervalKey: fps * 2,
            ] as [String: Any],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: W,
            kCVPixelBufferHeightKey as String: H,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        ])
        guard writer.canAdd(input) else { ShareFile.remove(url); throw Failure.writer }
        writer.add(input)
        guard writer.startWriting() else { ShareFile.remove(url); throw Failure.writer }
        writer.startSession(atSourceTime: .zero)

        // р7: cancelWriting / markAsFinished / finishWriting — только пока писатель пишет. Ушли в фон — кодер H.264 недоступен,
        // писатель сам переходит в .failed, и такой вызов на нём бросает исключение AVFoundation (вылет)
        func fail() -> Error {
            if writer.status == .writing { writer.cancelWriting() }
            ShareFile.remove(url)
            return why(stop)
        }

        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw fail() }
        for f in 0..<frames {
            if stop.isOn { throw fail() }
            var ok = true
            autoreleasepool {
                while !input.isReadyForMoreMediaData {
                    if stop.isOn || writer.status != .writing { ok = false; return }
                    Thread.sleep(forTimeInterval: 0.005)
                }
                var made: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) == kCVReturnSuccess, let pb = made else { ok = false; return }
                CVPixelBufferLockBaseAddress(pb, [])
                if let c = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                    FriendsFilmScene.flip(c)
                    scene.frame(Double(f) / Double(fps), in: c)
                } else { ok = false }
                CVPixelBufferUnlockBaseAddress(pb, [])
                // пока рисовали кадр, писатель мог упасть (приложение ушло в фон): добавлять кадр только в живой
                if ok, writer.status != .writing || !input.isReadyForMoreMediaData || !adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(fps))) { ok = false }
            }
            if !ok { throw fail() }
            if f % 8 == 0 {
                let p = min(0.98, Double(f) / Double(frames))
                Task { @MainActor in progress(p) }
            }
        }
        guard writer.status == .writing, !stop.isOn else { throw fail() }
        input.markAsFinished()
        let finished = DispatchSemaphore(value: 0)
        writer.finishWriting { finished.signal() }
        // не дождались за минуту — ролик не готов, но поток и «42 %» не висят вечно
        guard finished.wait(timeout: .now() + 60) == .success else { ShareFile.remove(url); throw why(stop) }
        guard writer.status == .completed, !stop.isOn else { ShareFile.remove(url); throw why(stop) }
        Task { @MainActor in progress(1) }
        return url
    }
}
