import Photos
import SwiftUI

/// The swiping screen: one photo at a time, with keep, delete and
/// add-to-album actions.
struct SortView: View {
    @Environment(PhotoLibrary.self) private var library
    @Environment(ProStore.self) private var pro
    @Environment(\.dismiss) private var dismiss
    @State private var fling: Decision?
    @State private var showingReview = false
    @State private var showingAlbumPicker = false
    /// Set when the user tried to file a photo before choosing an album:
    /// once they choose one, the photo goes straight there.
    @State private var fileAfterPicking = false
    /// The group being compared, frozen while the comparison is open.
    @State private var comparing: CompareGroup?
    @State private var showingComparePaywall = false
    /// Videos play without sound until the user turns it on.
    @State private var videoMuted = true

    private struct CompareGroup: Identifiable {
        let photos: [PHAsset]
        let startID: String
        let comparesLeft: Int?
        var id: String { startID }
    }

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            swipeView
        }
        .foregroundStyle(Theme.ink)
        .tint(Theme.primary)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingReview) {
            ReviewView()
        }
        .sheet(item: $comparing) { group in
            CompareView(photos: group.photos, startingWith: group.startID,
                        comparesLeft: group.comparesLeft) { deleting in
                library.decideGroup(group.photos, deleting: deleting)
                pro.recordCompare()
            }
        }
        .fullScreenCover(isPresented: $showingComparePaywall) {
            PaywallView(
                onClose: { showingComparePaywall = false },
                message: "You've compared \(ProStore.freeDailyCompares) groups of similar photos today. "
                    + "Pare Pro lets you compare as many as you like."
            )
        }
        .sheet(isPresented: $showingAlbumPicker, onDismiss: { fileAfterPicking = false }) {
            AlbumPickerView {
                if fileAfterPicking {
                    fileAfterPicking = false
                    // Let the sheet finish closing before the card flies off.
                    Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        fling = .album
                    }
                }
            }
        }
    }

    // MARK: - Similar photos

    /// Shown on a photo that has similar shots; tap to compare them.
    @ViewBuilder
    private func similarBadge(for photo: PHAsset) -> some View {
        let group = library.currentGroup
        if group.count > 1 {
            let isBurst = photo.burstIdentifier != nil
            Button {
                openCompare(group, from: photo)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: pro.canCompare ? "square.on.square" : "lock.fill")
                    Text(isBurst ? "Burst · \(group.count)" : "\(group.count) Similar")
                }
                .textStyle(.captionStrong)
                .foregroundStyle(Theme.photoChipInk)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Theme.photoChip, in: Capsule())
                .background(.ultraThinMaterial, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(PressScaleStyle())
            .transition(.opacity.combined(with: .scale(scale: 0.9)))
            .accessibilityLabel(isBurst ? "Compare \(group.count) burst photos" : "Compare \(group.count) similar photos")
            .accessibilityHint(pro.canCompare ? "" : "Needs Pare Pro: today's free comparisons are used up")
        }
    }

    private func openCompare(_ group: [PHAsset], from photo: PHAsset) {
        if pro.canCompare {
            comparing = CompareGroup(photos: group, startID: photo.localIdentifier,
                                     comparesLeft: pro.comparesLeftToday)
        } else {
            showingComparePaywall = true
        }
    }

    private func chooseAlbum(thenFile: Bool) {
        fileAfterPicking = thenFile
        showingAlbumPicker = true
    }

    // MARK: - Swiping

    private var swipeView: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.xs)

            ZStack {
                if let next = library.next {
                    PhotoCard(asset: next)
                        .scaleEffect(0.94)
                        .opacity(0.6)
                        .allowsHitTesting(false)
                        .id(next.localIdentifier)
                }
                if let current = library.current {
                    SwipeCard(
                        asset: current,
                        albumName: library.targetAlbum?.localizedTitle,
                        muted: videoMuted,
                        fling: $fling,
                        onNeedAlbum: { chooseAlbum(thenFile: true) },
                        onDecide: { library.decide($0) },
                        badge: {
                            if current.mediaType == .video {
                                VideoCardBadge(asset: current, muted: $videoMuted)
                            } else {
                                similarBadge(for: current)
                            }
                        }
                    )
                    .animation(.easeOut(duration: 0.2), value: library.currentGroup.count)
                    .id(current.localIdentifier)
                } else {
                    doneView
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, Theme.Spacing.lg)
            .frame(maxHeight: .infinity)

            VStack(spacing: Theme.Spacing.md) {
                albumChip
                controls
            }
            .padding(.bottom, Theme.Spacing.md)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(CircleButtonStyle())
            .accessibilityLabel("Home")
            Spacer()
            VStack(spacing: 2) {
                Text(library.sourceAlbum?.localizedTitle ?? "Pare")
                    .textStyle(.tagline)
                    .lineLimit(1)
                Text(statusLine)
                    .textStyle(.caption)
                    .foregroundStyle(Theme.inkMuted)
                    .contentTransition(.numericText())
                    .animation(.default, value: library.remaining)
            }
            Spacer()
            Button {
                showingReview = true
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(CircleButtonStyle())
            .disabled(library.toDelete.isEmpty)
            .accessibilityLabel("Review \(library.toDelete.count) photos marked for deletion")
        }
    }

    private var statusLine: String {
        let left = "\(library.remaining.formatted()) left"
        guard !library.toDelete.isEmpty else { return left }
        return "\(left) · \(library.toDelete.count.formatted()) marked"
    }

    private var controls: some View {
        let busy = library.current == nil || fling != nil
        return HStack(spacing: Theme.Spacing.lg) {
            Button {
                fling = nil
                library.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(CircleButtonStyle())
            .disabled(!library.canUndo)
            .accessibilityLabel("Undo")

            Button { fling = .delete } label: {
                Image(systemName: "trash.fill")
            }
            .buttonStyle(TintedCircleButtonStyle(color: Theme.destructive))
            .disabled(busy)
            .accessibilityLabel("Delete")

            Button {
                if library.targetAlbum == nil {
                    chooseAlbum(thenFile: true)
                } else {
                    fling = .album
                }
            } label: {
                Image(systemName: "folder.fill")
            }
            .buttonStyle(TintedCircleButtonStyle(color: Theme.primary, size: 56))
            .disabled(busy)
            .accessibilityLabel(library.targetAlbum.map { "Add to \($0.localizedTitle ?? "album")" } ?? "Add to album")

            Button { fling = .keep } label: {
                Image(systemName: "heart.fill")
            }
            .buttonStyle(TintedCircleButtonStyle(color: Theme.positive))
            .disabled(busy)
            .accessibilityLabel("Keep")

            // Balances the undo button so the three main buttons stay centered.
            Color.clear
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
    }

    /// Shows where a swipe up goes; tap to change it.
    private var albumChip: some View {
        Button {
            chooseAlbum(thenFile: false)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up")
                    .foregroundStyle(Theme.inkMuted)
                Image(systemName: "folder")
                    .foregroundStyle(Theme.primary)
                Text(library.targetAlbum?.localizedTitle ?? "Choose an album")
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.inkMuted)
            }
            .textStyle(.caption)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 32)
            .background(Theme.controlFill, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .disabled(library.current == nil)
        .accessibilityLabel("Swipe up adds to: \(library.targetAlbum?.localizedTitle ?? "no album chosen")")
        .accessibilityHint("Choose a different album")
    }

    private var doneView: some View {
        VStack(spacing: Theme.Spacing.md) {
            Text("All caught up.")
                .textStyle(.display)
            let things = library.mediaKind == .photos ? "photo" : "photo and video"
            let reviewed = library.sourceAlbum == nil
                ? "You've reviewed every \(things)."
                : "You've reviewed every \(things) in \(library.sourceAlbum?.localizedTitle ?? "this album")."
            Text(library.toDelete.isEmpty
                 ? reviewed
                 : "\(reviewed) Look over the \(library.toDelete.count) you marked, then delete them.")
                .textStyle(.body)
                .foregroundStyle(Theme.inkMuted)
            if !library.toDelete.isEmpty {
                Button("Review") { showingReview = true }
                    .buttonStyle(PillButtonStyle())
                    .padding(.top, Theme.Spacing.sm)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Theme.Spacing.lg)
    }
}
