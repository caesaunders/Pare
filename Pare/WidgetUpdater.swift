import Photos
import UIKit
import WidgetKit

/// Keeps the widgets up to date. Counts are saved after every decision;
/// the Up Next photos are chosen again when the library loads and when
/// the app goes to the background, and then the widgets are reloaded.
extension PhotoLibrary {
    /// How many photos the Up Next widget rotates through.
    private static let upNextCount = 6
    /// Longest side of the photo copies saved for the widget, in pixels.
    private static let upNextPixels: CGFloat = 700

    /// Saves the current counts for the widgets. Cheap enough to run on every swipe.
    func saveWidgetCounts() {
        var snapshot = WidgetSnapshot.load() ?? WidgetSnapshot()
        let previous = snapshot
        snapshot.totalPhotos = totalPhotos
        snapshot.sortedCount = sortedCount
        snapshot.leftToSort = libraryRemaining
        snapshot.deleted = deletedCount
        snapshot.addedToAlbums = filedTotal
        if snapshot != previous { snapshot.save() }
    }

    /// Picks new Up Next photos, saves everything and reloads the widgets.
    func refreshWidgets() {
        guard hasAccess else { return }
        saveWidgetCounts()
        // A few random photos still to sort, so the widget shows a mix.
        let candidates = Array(queue.dropFirst(index).shuffled().prefix(Self.upNextCount))
        widgetRefresh?.cancel()
        // Ask for a little time to finish if the app is going to the background.
        let background = UIApplication.shared.beginBackgroundTask(withName: "Update widgets")
        widgetRefresh = Task {
            defer { UIApplication.shared.endBackgroundTask(background) }
            await saveUpNextPhotos(candidates)
            guard !Task.isCancelled else { return }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func saveUpNextPhotos(_ assets: [PHAsset]) async {
        guard let directory = WidgetShared.upNextDirectory else { return }
        let files = FileManager.default
        try? files.createDirectory(at: directory, withIntermediateDirectories: true)

        var saved: [WidgetSnapshot.Photo] = []
        for asset in assets {
            guard !Task.isCancelled else { return }
            guard let image = await widgetImage(for: asset),
                  let data = image.jpegData(compressionQuality: 0.8) else { continue }
            let name = UUID().uuidString + ".jpg"
            do {
                try data.write(to: directory.appending(path: name), options: .atomic)
                saved.append(.init(id: asset.localIdentifier, file: name))
            } catch {
                continue
            }
        }
        guard !Task.isCancelled else { return }

        var snapshot = WidgetSnapshot.load() ?? WidgetSnapshot()
        snapshot.upNext = saved
        snapshot.save()

        // Remove the copies of photos the widget no longer shows.
        let keep = Set(saved.map(\.file))
        for file in (try? files.contentsOfDirectory(atPath: directory.path())) ?? [] where !keep.contains(file) {
            try? files.removeItem(at: directory.appending(path: file))
        }
    }

    private func widgetImage(for asset: PHAsset) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat  // one callback, at the size asked for
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        let size = CGSize(width: Self.upNextPixels, height: Self.upNextPixels)
        return await withCheckedContinuation { continuation in
            imageManager.requestImage(for: asset, targetSize: size, contentMode: .aspectFill,
                                      options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}
