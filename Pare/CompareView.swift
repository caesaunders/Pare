import Photos
import SwiftUI

/// A burst or a set of similar shots, side by side, to choose which to
/// keep. Every photo starts as kept; nothing is deleted until the user
/// reviews the photos marked for deletion.
struct CompareView: View {
    let photos: [PHAsset]
    /// Free comparisons left today, counting this one, or nil when unlimited.
    let comparesLeft: Int?
    /// Called with the photos to mark for deletion when the user taps Done.
    let onDone: (_ deleting: Set<String>) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selection: String
    @State private var deleting: Set<String> = []

    init(photos: [PHAsset], startingWith startID: String?, comparesLeft: Int?,
         onDone: @escaping (Set<String>) -> Void) {
        self.photos = photos
        self.comparesLeft = comparesLeft
        self.onDone = onDone
        let start = photos.first { $0.localIdentifier == startID } ?? photos.first
        _selection = State(initialValue: start?.localIdentifier ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.md)

            TabView(selection: $selection) {
                ForEach(photos, id: \.localIdentifier) { photo in
                    page(for: photo)
                        .tag(photo.localIdentifier)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxHeight: .infinity)

            VStack(spacing: Theme.Spacing.md) {
                choiceButtons
                filmstrip
                footer
            }
            .padding(.bottom, Theme.Spacing.md)
        }
        .background(Theme.canvas.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .tint(Theme.primary)
        .sensoryFeedback(.selection, trigger: deleting)
    }

    // MARK: - Header

    private var isBurst: Bool { photos.first?.burstIdentifier != nil }

    private var position: Int {
        (photos.firstIndex { $0.localIdentifier == selection } ?? 0) + 1
    }

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(CircleButtonStyle())
            .accessibilityLabel("Cancel")
            Spacer()
            VStack(spacing: 2) {
                Text(isBurst ? "Burst" : "Similar Photos")
                    .textStyle(.tagline)
                Text("\(position) of \(photos.count)")
                    .textStyle(.caption)
                    .foregroundStyle(Theme.inkMuted)
                    .monospacedDigit()
            }
            Spacer()
            // Balances the cancel button so the title stays centered.
            Color.clear
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Photos

    private func page(for photo: PHAsset) -> some View {
        let marked = deleting.contains(photo.localIdentifier)
        return PhotoCard(asset: photo) {
            ZStack(alignment: .top) {
                Color.black.opacity(marked ? 0.35 : 0)
                if marked {
                    Label("Delete", systemImage: "trash.fill")
                        .textStyle(.captionStrong)
                        .foregroundStyle(Theme.photoChipInk)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Theme.photoChip, in: Capsule())
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.top, Theme.Spacing.md)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: marked)
            .allowsHitTesting(false)
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.vertical, Theme.Spacing.lg)
    }

    // MARK: - Keep or delete

    private var choiceButtons: some View {
        let marked = deleting.contains(selection)
        return VStack(spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.sm) {
                ChoiceButton(title: "Delete", symbol: "trash", color: Theme.destructive,
                             isSelected: marked) {
                    deleting.insert(selection)
                }
                ChoiceButton(title: "Keep", symbol: "heart", color: Theme.positive,
                             isSelected: !marked) {
                    deleting.remove(selection)
                }
            }
            Button("Keep Only This One") {
                deleting = Set(photos.map(\.localIdentifier)).subtracting([selection])
            }
            .textStyle(.caption)
            .frame(minHeight: 44)
            .disabled(deleting.count == photos.count - 1 && !marked)
        }
        .padding(.horizontal, Theme.Spacing.lg)
    }

    /// Thumbnails of every photo in the group; tap one to look at it.
    private var filmstrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(photos, id: \.localIdentifier) { photo in
                        thumbnail(for: photo)
                            .id(photo.localIdentifier)
                    }
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, 3)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, id in
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .frame(height: 64)
    }

    private func thumbnail(for photo: PHAsset) -> some View {
        let id = photo.localIdentifier
        let marked = deleting.contains(id)
        let isSelected = id == selection
        return Button {
            withAnimation { selection = id }
        } label: {
            AssetImage(asset: photo, targetSize: CGSize(width: 160, height: 160), contentMode: .fill)
                .frame(width: 52, height: 52)
                .overlay {
                    if marked {
                        Color.black.opacity(0.45)
                        Image(systemName: "trash.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.sm + 2, style: .continuous)
                        .strokeBorder(isSelected ? Theme.primary : .clear, lineWidth: 2.5)
                        .padding(-3)
                }
                .padding(3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Photo \((photos.firstIndex { $0.localIdentifier == id } ?? 0) + 1)"
                            + (marked ? ", marked for deletion" : ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Button {
                onDone(deleting)
                dismiss()
            } label: {
                Text(doneTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PillButtonStyle())

            if let comparesLeft {
                Text(comparesLeft <= 1
                     ? "This is your last free comparison today."
                     : "\(comparesLeft) free comparisons left today.")
                    .textStyle(.finePrint)
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .padding(.horizontal, Theme.Spacing.lg)
    }

    private var doneTitle: String {
        switch deleting.count {
        case 0: "Keep All"
        case photos.count: "Mark All for Deletion"
        default: "Mark \(deleting.count) for Deletion"
        }
    }
}

/// A half-width toggle for keeping or deleting the photo on screen.
private struct ChoiceButton: View {
    let title: String
    let symbol: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: isSelected ? symbol + ".fill" : symbol)
                .textStyle(.bodyStrong)
                .foregroundStyle(isSelected ? color : Theme.inkMuted)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    Capsule().fill(isSelected
                                   ? color.opacity(colorScheme == .dark ? 0.24 : 0.14)
                                   : Theme.controlFill)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
