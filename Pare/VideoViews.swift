import AVFoundation
import Photos
import SwiftUI

/// Plays a video from the library on a loop, filling its frame. The
/// photo's still image shows underneath until the first frame is ready.
struct LoopingVideoView: UIViewRepresentable {
    let asset: PHAsset
    var muted = true

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.load(asset)
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {
        view.player.isMuted = muted
    }

    static func dismantleUIView(_ view: PlayerView, coordinator: ()) {
        view.stop()
    }

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

        let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?
        private var request: PHImageRequestID?

        func load(_ asset: PHAsset) {
            backgroundColor = .clear
            playerLayer.videoGravity = .resizeAspectFill
            playerLayer.player = player
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false

            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true  // stream iCloud originals when needed
            options.deliveryMode = .automatic
            request = PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { [weak self] item, _ in
                guard let item else { return }
                DispatchQueue.main.async {
                    guard let self, self.request != nil else { return }
                    self.looper = AVPlayerLooper(player: self.player, templateItem: item)
                    self.player.play()
                }
            }
        }

        func stop() {
            if let request { PHImageManager.default().cancelImageRequest(request) }
            request = nil
            player.pause()
            looper?.disableLooping()
            looper = nil
            player.removeAllItems()
        }
    }
}

/// A video's length, such as "1:05".
func videoLength(of asset: PHAsset) -> String {
    Duration.seconds(asset.duration.rounded()).formatted(.time(pattern: .minuteSecond))
}

/// Sits on a video card: a sound switch, the video's length and its size.
struct VideoCardBadge: View {
    let asset: PHAsset
    @Binding var muted: Bool

    @Environment(PhotoLibrary.self) private var library
    @State private var size: Int64?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                muted.toggle()
            } label: {
                Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 34, height: 34)
                    .background(Theme.photoChip, in: Circle())
                    .background(.ultraThinMaterial, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel(muted ? "Turn sound on" : "Turn sound off")

            HStack(spacing: 6) {
                Text(videoLength(of: asset))
                    .monospacedDigit()
                if let size {
                    Text("·")
                    Text(size.formatted(.byteCount(style: .file)))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Theme.photoChip, in: Capsule())
            .background(.ultraThinMaterial, in: Capsule())
            .accessibilityElement(children: .combine)
        }
        .textStyle(.captionStrong)
        .foregroundStyle(Theme.photoChipInk)
        .task(id: asset.localIdentifier) {
            size = nil
            size = await library.size(of: asset)
        }
    }
}

/// A video's length in the corner of a thumbnail, as in the Photos app.
struct VideoLengthLabel: View {
    let asset: PHAsset

    var body: some View {
        Text(videoLength(of: asset))
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 2)
            .padding(4)
            .accessibilityLabel("Video, \(videoLength(of: asset))")
    }
}
