import Photos
import UIKit
import Vision

/// Finds the photos that belong with a given photo: the other frames of a
/// burst, or near-identical shots taken moments apart.
///
/// Everything runs on the device. Similar shots are found with Vision's
/// image feature prints, which score how alike two pictures look; only
/// photos taken within a minute of each other are compared, so it stays
/// fast in a large library.
///
/// The simulator can't run Vision's model (it returns the same score for
/// every photo), so there a plain pixel comparison stands in. It catches
/// exact and near-exact copies, enough to try the feature out.
final class SimilarFinder: @unchecked Sendable {
    /// How alike two photos must look to count as similar. Small edits
    /// to the same shot score under about 0.5; different scenes score 0.7
    /// and up.
    static let maxDistance: Float = 0.55
    /// How far apart in time two photos can be and still count as similar.
    static let window: TimeInterval = 60
    /// The most nearby photos to compare, so a busy minute stays quick.
    static let maxCandidates = 40

    private let lock = NSLock()
    private var prints: [String: Fingerprint] = [:]
    private let imageManager = PHImageManager()

    /// The photos that go with `asset`, oldest first and including it, or
    /// an empty array when it stands alone. Photos in `sorted` are left out.
    /// Call it away from the main thread: it reads and analyzes images.
    func group(for asset: PHAsset, excluding sorted: Set<String>) -> [PHAsset] {
        let burst = burstFrames(of: asset, excluding: sorted)
        if burst.count > 1 { return burst }
        return similarShots(to: asset, excluding: sorted)
    }

    // MARK: - Bursts

    /// Every frame of a burst. Apps normally see only one frame of each
    /// burst; this fetches the rest too.
    private func burstFrames(of asset: PHAsset, excluding sorted: Set<String>) -> [PHAsset] {
        guard let burstID = asset.burstIdentifier else { return [] }
        let options = PHFetchOptions()
        options.includeAllBurstAssets = true
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        var frames: [PHAsset] = []
        PHAsset.fetchAssets(withBurstIdentifier: burstID, options: options).enumerateObjects { frame, _, _ in
            if frame.localIdentifier == asset.localIdentifier || !sorted.contains(frame.localIdentifier) {
                frames.append(frame)
            }
        }
        return frames
    }

    // MARK: - Similar shots

    private func similarShots(to asset: PHAsset, excluding sorted: Set<String>) -> [PHAsset] {
        guard let date = asset.creationDate else { return [] }
        let options = PHFetchOptions()
        options.predicate = NSPredicate(
            format: "mediaType == %d AND creationDate >= %@ AND creationDate <= %@",
            PHAssetMediaType.image.rawValue,
            date.addingTimeInterval(-Self.window) as NSDate,
            date.addingTimeInterval(Self.window) as NSDate
        )
        var nearby: [PHAsset] = []
        PHAsset.fetchAssets(with: options).enumerateObjects { candidate, _, _ in
            if candidate.localIdentifier != asset.localIdentifier,
               !sorted.contains(candidate.localIdentifier) {
                nearby.append(candidate)
            }
        }
        guard !nearby.isEmpty else { return [] }

        // Compare the photos closest in time first.
        func gap(_ other: PHAsset) -> TimeInterval {
            abs((other.creationDate ?? date).timeIntervalSince(date))
        }
        nearby.sort { gap($0) < gap($1) }
        nearby = Array(nearby.prefix(Self.maxCandidates))

        guard let start = featurePrint(of: asset) else { return [] }

        // Grow the group from the photo outwards, so a run of shots that
        // drifts slightly from frame to frame stays together.
        var members: [(asset: PHAsset, print: Fingerprint)] = [(asset, start)]
        var unchecked = nearby.compactMap { candidate in
            featurePrint(of: candidate).map { (asset: candidate, print: $0) }
        }
        var frontier = [start]
        while let current = frontier.popLast() {
            var stillUnchecked: [(asset: PHAsset, print: Fingerprint)] = []
            for candidate in unchecked {
                if current.isSimilar(to: candidate.print) {
                    members.append(candidate)
                    frontier.append(candidate.print)
                } else {
                    stillUnchecked.append(candidate)
                }
            }
            unchecked = stillUnchecked
        }

        guard members.count > 1 else { return [] }
        return members.map(\.asset).sorted {
            ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast)
        }
    }

    /// The photo's fingerprint, worked out once and then remembered.
    private func featurePrint(of asset: PHAsset) -> Fingerprint? {
        let id = asset.localIdentifier
        lock.lock()
        let saved = prints[id]
        lock.unlock()
        if let saved { return saved }

        guard let image = thumbnail(of: asset), let cgImage = image.cgImage,
              let print = Fingerprint(cgImage, orientation: CGImagePropertyOrientation(image.imageOrientation))
        else { return nil }

        lock.lock()
        prints[id] = print
        lock.unlock()
        return print
    }

    /// A small copy of the photo, enough to judge what it shows. Uses only
    /// what's on the device, so it never waits for iCloud.
    private func thumbnail(of asset: PHAsset) -> UIImage? {
        let options = PHImageRequestOptions()
        options.isSynchronous = true
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        var result: UIImage?
        imageManager.requestImage(for: asset, targetSize: CGSize(width: 360, height: 360),
                                  contentMode: .aspectFit, options: options) { image, _ in
            result = image
        }
        return result
    }
}

/// What a photo looks like, boiled down so two photos can be compared.
private enum Fingerprint {
    case vision(VNFeaturePrintObservation)
    /// A 16 × 16 grayscale copy, for the simulator.
    case pixels([UInt8])

    /// How different two pixel fingerprints can be, as the average change
    /// per pixel from 0 to 1, and still count as the same shot.
    static let maxPixelDifference: Float = 0.08

    init?(_ image: CGImage, orientation: CGImagePropertyOrientation) {
        #if targetEnvironment(simulator)
        let size = 16
        var pixels = [UInt8](repeating: 0, count: size * size)
        let drawn = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: size, height: size,
                                          bitsPerComponent: 8, bytesPerRow: size,
                                          space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        guard drawn else { return nil }
        self = .pixels(pixels)
        #else
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation)
        guard (try? handler.perform([request])) != nil,
              let print = request.results?.first else { return nil }
        self = .vision(print)
        #endif
    }

    func isSimilar(to other: Fingerprint) -> Bool {
        switch (self, other) {
        case let (.vision(a), .vision(b)):
            var distance = Float.greatestFiniteMagnitude
            try? a.computeDistance(&distance, to: b)
            return distance <= SimilarFinder.maxDistance
        case let (.pixels(a), .pixels(b)) where a.count == b.count:
            let total = zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            return Float(total) / Float(a.count * 255) <= Self.maxPixelDifference
        default:
            return false
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
