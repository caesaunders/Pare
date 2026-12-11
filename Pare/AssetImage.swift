import Photos
import SwiftUI

/// Loads and shows one photo from the library.
struct AssetImage: View {
    let asset: PHAsset
    var targetSize: CGSize = PhotoLibrary.cardImageSize
    var contentMode: ContentMode = .fit

    @Environment(PhotoLibrary.self) private var library
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ProgressView()
            }
        }
        .task(id: asset.localIdentifier) {
            image = nil
            for await loaded in images() {
                image = loaded
            }
        }
    }

    /// Opportunistic delivery sends a quick low-quality image, then the sharp one.
    private func images() -> AsyncStream<UIImage> {
        AsyncStream { continuation in
            let id = library.imageManager.requestImage(
                for: asset, targetSize: targetSize, contentMode: .aspectFit,
                options: PhotoLibrary.imageOptions
            ) { image, info in
                if let image { continuation.yield(image) }
                let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                let failed = info?[PHImageErrorKey] != nil || (info?[PHImageCancelledKey] as? Bool) == true
                if !degraded || failed { continuation.finish() }
            }
            continuation.onTermination = { [manager = library.imageManager] _ in
                manager.cancelImageRequest(id)
            }
        }
    }
}
