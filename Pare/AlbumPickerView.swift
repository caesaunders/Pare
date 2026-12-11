import Photos
import SwiftUI

/// Lists the user's albums so they can choose where a swipe up sends a
/// photo, or create a new album.
struct AlbumPickerView: View {
    /// Called after an album is chosen or created.
    var onPick: () -> Void = {}

    @Environment(PhotoLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var showingNewAlbum = false
    @State private var newAlbumName = ""
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(spacing: Theme.Spacing.sm) {
                        Text("Swiping up adds a photo to this album and keeps it.")
                            .textStyle(.caption)
                            .foregroundStyle(Theme.inkMuted)
                            .multilineTextAlignment(.center)
                            .padding(.bottom, Theme.Spacing.xs)

                        newAlbumRow
                        ForEach(library.albums, id: \.localIdentifier) { album in
                            albumRow(album)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.bottom, Theme.Spacing.lg)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .tint(Theme.primary)
        .onAppear { library.loadAlbums() }
        .alert("New Album", isPresented: $showingNewAlbum) {
            TextField("Title", text: $newAlbumName)
            Button("Cancel", role: .cancel) { newAlbumName = "" }
            Button("Create") { Task { await createAlbum() } }
                .disabled(newAlbumName.trimmingCharacters(in: .whitespaces).isEmpty)
        } message: {
            Text("The album is added to your Photos library.")
        }
        .alert("Couldn't create album", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        ZStack {
            Text("Swipe-up album")
                .textStyle(.tagline)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .textStyle(.body)
                    .foregroundStyle(Theme.primary)
                    .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.top, Theme.Spacing.md)
        .padding(.bottom, Theme.Spacing.xs)
    }

    private var newAlbumRow: some View {
        Button {
            newAlbumName = ""
            showingNewAlbum = true
        } label: {
            row {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 56, height: 56)
                    .background(Theme.primary.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            } title: {
                Text("New Album")
                    .textStyle(.bodyStrong)
                    .foregroundStyle(Theme.primary)
            } trailing: {
                EmptyView()
            }
        }
        .buttonStyle(PressScaleStyle())
    }

    private func albumRow(_ album: PHAssetCollection) -> some View {
        let isSelected = album.localIdentifier == library.targetAlbum?.localIdentifier
        return Button {
            library.setTargetAlbum(album)
            dismiss()
            onPick()
        } label: {
            row {
                AlbumThumbnail(album: album)
            } title: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(album.localizedTitle ?? "Untitled")
                        .textStyle(.bodyStrong)
                        .lineLimit(1)
                    Text(PHAsset.fetchAssets(in: album, options: nil).count.formatted())
                        .textStyle(.caption)
                        .foregroundStyle(Theme.inkMuted)
                }
            } trailing: {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.primary)
                }
            }
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// A white card with a thumbnail, a title and an optional trailing mark.
    private func row<Thumb: View, Title: View, Trailing: View>(
        @ViewBuilder thumbnail: () -> Thumb,
        @ViewBuilder title: () -> Title,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            thumbnail()
            title()
            Spacer(minLength: 0)
            trailing()
        }
        .padding(Theme.Spacing.sm)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
    }

    private func createAlbum() async {
        let name = newAlbumName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        do {
            try await library.createAlbum(named: name)
            dismiss()
            onPick()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// The album's cover photo, or a folder glyph if it's empty.
private struct AlbumThumbnail: View {
    let album: PHAssetCollection

    var body: some View {
        Group {
            if let cover = PHAsset.fetchKeyAssets(in: album, options: nil)?.firstObject {
                AssetImage(asset: cover, targetSize: CGSize(width: 168, height: 168), contentMode: .fill)
            } else {
                Image(systemName: "folder")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .frame(width: 56, height: 56)
        .background(Theme.controlFill)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }
}
