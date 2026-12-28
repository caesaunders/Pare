import Photos
import SwiftUI

/// Chooses what to sort: the whole library, Favorites or one of the user's
/// albums. Styled like the album lists in the Photos app.
struct SortFromPickerView: View {
    @Environment(PhotoLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var albums: [(album: PHAssetCollection, count: Int)] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(title: "All Photos", count: nil, cover: nil,
                        isSelected: library.sourceAlbum == nil) {
                        library.setSourceAlbum(nil)
                    }
                } footer: {
                    Text("Your overall progress always counts the whole library.")
                }

                if !albums.isEmpty {
                    Section("Albums") {
                        ForEach(albums, id: \.album.localIdentifier) { item in
                            row(title: item.album.localizedTitle ?? "Untitled",
                                count: item.count,
                                cover: PHAsset.fetchKeyAssets(in: item.album, options: nil)?.firstObject,
                                isSelected: item.album.localIdentifier == library.sourceAlbum?.localIdentifier) {
                                library.setSourceAlbum(item.album)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Sort From")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Color(.systemBlue))
        .onAppear(perform: loadAlbums)
    }

    private func loadAlbums() {
        // Empty albums, and albums with nothing of the kind being sorted,
        // are left out.
        albums = library.sortableAlbums()
            .map { ($0, library.items(in: $0).count) }
            .filter { $0.count > 0 }
    }

    private func countText(_ count: Int) -> String {
        switch library.mediaKind {
        case .photos: count == 1 ? "1 photo" : "\(count.formatted()) photos"
        case .videos: count == 1 ? "1 video" : "\(count.formatted()) videos"
        case .both: count == 1 ? "1 item" : "\(count.formatted()) items"
        }
    }

    private func row(title: String, count: Int?, cover: PHAsset?, isSelected: Bool,
                     action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Color(.secondarySystemBackground)
                    .frame(width: 48, height: 48)
                    .overlay {
                        if let cover {
                            AssetImage(asset: cover, targetSize: CGSize(width: 144, height: 144),
                                       contentMode: .fill)
                        } else {
                            Image(systemName: count == nil ? "photo.on.rectangle" : "rectangle.stack")
                                .foregroundStyle(.tint)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let count {
                        Text(countText(count))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
