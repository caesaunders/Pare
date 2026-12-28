import Photos
import SwiftUI

/// A photo shown at its own aspect ratio, resting on the canvas with the
/// system's one photo shadow.
struct PhotoCard<Overlay: View>: View {
    let asset: PHAsset
    /// Plays a video on a loop, over its still image.
    var playsVideo = false
    var muted = true
    @ViewBuilder var overlay: Overlay

    var body: some View {
        Theme.surface
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                AssetImage(asset: asset, contentMode: .fill)
            }
            .overlay {
                if playsVideo && asset.mediaType == .video {
                    LoopingVideoView(asset: asset, muted: muted)
                        .allowsHitTesting(false)
                }
            }
            .overlay { overlay }
            .overlay(alignment: .bottomLeading) {
                if let date = asset.creationDate {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .textStyle(.finePrint)
                        .foregroundStyle(Theme.photoChipInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.photoChip, in: Capsule())
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(Theme.Spacing.sm)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
            .photoShadow()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var aspectRatio: CGFloat {
        guard asset.pixelWidth > 0, asset.pixelHeight > 0 else { return 3 / 4 }
        return CGFloat(asset.pixelWidth) / CGFloat(asset.pixelHeight)
    }
}

extension PhotoCard where Overlay == EmptyView {
    init(asset: PHAsset) {
        self.init(asset: asset) { EmptyView() }
    }
}

/// The draggable photo. Swipe right to keep, left to delete, up to add it
/// to the chosen album.
struct SwipeCard<Badge: View>: View {
    let asset: PHAsset
    /// The album a swipe up adds to, or nil if none is chosen yet.
    let albumName: String?
    /// For a video: whether it plays without sound.
    var muted = true
    /// Set by the buttons to fling the card away without dragging.
    @Binding var fling: Decision?
    /// Called when the user swipes up before choosing an album.
    let onNeedAlbum: () -> Void
    let onDecide: (Decision) -> Void
    /// Shown in the photo's bottom corner, and hidden while dragging.
    @ViewBuilder var badge: Badge

    @State private var offset: CGSize = .zero
    private let threshold: CGFloat = 110

    var body: some View {
        GeometryReader { geo in
            PhotoCard(asset: asset, playsVideo: true, muted: muted) {
                swipeFeedback
                    .overlay(alignment: .bottomTrailing) {
                        badge
                            .padding(Theme.Spacing.sm)
                            .opacity(offset == .zero ? 1 : 0)
                            .animation(.easeOut(duration: 0.15), value: offset == .zero)
                    }
            }
            .offset(offset)
            .rotationEffect(.degrees(Double(offset.width / 22)), anchor: .bottom)
            .gesture(
                DragGesture()
                    .onChanged { offset = $0.translation }
                    .onEnded { value in finishDrag(value, in: geo.size) }
            )
            .onChange(of: fling) { _, decision in
                if let decision { flyAway(decision, in: geo.size) }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: isPastThreshold) { _, past in past }
    }

    private func finishDrag(_ value: DragGesture.Value, in size: CGSize) {
        let moved = value.translation
        let predicted = value.predictedEndTranslation
        let isVertical = abs(moved.height) > abs(moved.width)

        if isVertical && (moved.height < -threshold || predicted.height < -threshold * 2) {
            if albumName == nil {
                springBack()
                onNeedAlbum()
            } else {
                flyAway(.album, in: size)
            }
        } else if !isVertical && (moved.width > threshold || predicted.width > threshold * 2) {
            flyAway(.keep, in: size)
        } else if !isVertical && (moved.width < -threshold || predicted.width < -threshold * 2) {
            flyAway(.delete, in: size)
        } else {
            springBack()
        }
    }

    // MARK: - Swipe feedback

    private var pending: Decision? {
        if offset.height < -4 && -offset.height > abs(offset.width) { return .album }
        if offset.width > 4 { return .keep }
        if offset.width < -4 { return .delete }
        return nil
    }

    /// How far the card has been dragged toward a decision, from 0 to 1.
    private var progress: Double {
        switch pending {
        case .album: min(Double(-offset.height / threshold), 1)
        case .keep, .delete: min(Double(abs(offset.width) / threshold), 1)
        case nil: 0
        }
    }

    private var isPastThreshold: Bool { progress >= 1 }

    /// The photo dims as it heads for deletion, and a small translucent
    /// label names what letting go will do.
    @ViewBuilder
    private var swipeFeedback: some View {
        ZStack(alignment: .top) {
            Color.black
                .opacity(pending == .delete ? 0.35 * progress : 0)

            if let pending {
                label(for: pending)
                    .padding(.top, Theme.Spacing.md)
            }
        }
        .allowsHitTesting(false)
    }

    private func label(for decision: Decision) -> some View {
        let symbol: String
        let color: Color
        let text: String
        switch decision {
        case .keep:
            (symbol, color, text) = ("heart", Theme.positive, "Keep")
        case .delete:
            (symbol, color, text) = ("trash", Theme.destructive, "Delete")
        case .album:
            (symbol, color, text) = ("folder", Theme.primary, albumName.map { "Add to \($0)" } ?? "Choose an album")
        }

        return HStack(spacing: 6) {
            Image(systemName: isPastThreshold ? symbol + ".fill" : symbol)
                .foregroundStyle(color)
                .contentTransition(.symbolEffect(.replace))
            Text(text)
                .lineLimit(1)
        }
        .textStyle(.captionStrong)
        .foregroundStyle(Theme.photoChipInk)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.photoChip, in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .frame(maxWidth: 260)
        .opacity(progress)
        .offset(y: -8 * (1 - progress))
        .scaleEffect(isPastThreshold ? 1.04 : 1)
        .animation(.easeOut(duration: 0.2), value: isPastThreshold)
    }

    // MARK: - Motion

    private func springBack() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { offset = .zero }
    }

    private func flyAway(_ decision: Decision, in size: CGSize) {
        let target: CGSize = switch decision {
        case .keep: CGSize(width: size.width * 1.5, height: offset.height + 40)
        case .delete: CGSize(width: -size.width * 1.5, height: offset.height + 40)
        case .album: CGSize(width: offset.width, height: -size.height * 1.5)
        }
        withAnimation(.easeOut(duration: 0.25)) {
            offset = target
        } completion: {
            fling = nil
            onDecide(decision)
        }
    }
}
