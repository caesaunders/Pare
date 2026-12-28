import Photos
import SwiftUI

enum Decision {
    /// Keep the photo where it is.
    case keep
    /// Queue the photo for deletion.
    case delete
    /// Keep the photo and add it to the chosen album.
    case album
}

/// Holds the queue of photos to review and the decisions made so far.
/// Decisions are saved, so photos you've already reviewed don't come back
/// and the delete queue survives closing the app.
@MainActor
@Observable
final class PhotoLibrary {
    enum SortOrder: String, CaseIterable, Identifiable {
        case newest = "Newest first"
        case oldest = "Oldest first"
        case random = "Random"
        /// Biggest files first. Pare Pro only.
        case largest = "Largest first"
        var id: String { rawValue }

        var needsPro: Bool { self == .largest }
    }

    /// What to sort. Videos are Pare Pro only.
    enum MediaKind: String, CaseIterable, Identifiable {
        case photos, videos, both
        var id: String { rawValue }

        var title: String {
            switch self {
            case .photos: "Photos"
            case .videos: "Videos"
            case .both: "Photos and Videos"
            }
        }

        /// For sentences: "12 photos left".
        var noun: String { title.lowercased() }

        func includes(_ type: PHAssetMediaType) -> Bool {
            switch self {
            case .photos: type == .image
            case .videos: type == .video
            case .both: type == .image || type == .video
            }
        }

        var predicate: NSPredicate {
            switch self {
            case .photos: NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            case .videos: NSPredicate(format: "mediaType == %d", PHAssetMediaType.video.rawValue)
            case .both: NSPredicate(format: "mediaType == %d OR mediaType == %d",
                                    PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
            }
        }
    }

    private(set) var authorization: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    private(set) var queue: [PHAsset] = []
    private(set) var index = 0
    private(set) var toDelete: [PHAsset] = []
    private(set) var isLoading = false
    private(set) var keptCount = 0
    /// Photos in the library right now.
    private(set) var totalPhotos = 0
    /// Photos added to an album with a swipe up, all time. Never reset;
    /// an undo takes one back off.
    private(set) var filedTotal = 0
    /// Photos deleted through the app, all time. Never reset.
    private(set) var deletedCount = 0
    /// Filed photos still counted as sorted. Resets with "Show Kept Photos
    /// Again", since those photos go back in the queue; used only to split
    /// the sorted photos into kept and filed.
    private var filedCount = 0
    /// The order chosen. Largest first falls back to newest first without Pro.
    var sortOrder: SortOrder = .newest {
        didSet { if oldValue != sortOrder { reload() } }
    }

    /// Whether Pare Pro features are on. The app keeps this in step with
    /// ProStore; it decides whether videos and largest first can be used.
    var proUnlocked = false {
        didSet { if oldValue != proUnlocked { reload() } }
    }

    /// What the user chose to sort, used once Pro is on.
    private var chosenMediaKind: MediaKind =
        MediaKind(rawValue: UserDefaults.standard.string(forKey: "mediaKind") ?? "") ?? .both

    /// What's being sorted: always photos without Pro.
    var mediaKind: MediaKind {
        get { proUnlocked ? chosenMediaKind : .photos }
        set {
            guard newValue != chosenMediaKind else { return }
            chosenMediaKind = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: "mediaKind")
            reload()
        }
    }

    private var effectiveOrder: SortOrder {
        sortOrder.needsPro && !proUnlocked ? .newest : sortOrder
    }

    /// Editable albums in the user's library, for the swipe-up action.
    private(set) var albums: [PHAssetCollection] = []
    /// Where a swipe up sends the photo.
    private(set) var targetAlbum: PHAssetCollection?
    /// The album being sorted, or nil to sort the whole library.
    private(set) var sourceAlbum: PHAssetCollection?
    /// A problem to show the user, such as an album that couldn't be updated.
    var errorMessage: String?
    /// Set when a widget asks to start sorting; the home page opens the
    /// sorting screen and clears it.
    var sortRequested = false
    /// A photo to put first in line once the library has loaded.
    private var pendingFrontPhotoID: String?
    private var loadsInProgress = 0
    /// The widget update in progress, so a newer one can replace it.
    @ObservationIgnored var widgetRefresh: Task<Void, Never>?

    /// One undoable step: a single photo, or a whole group sorted at once.
    private struct Step {
        let asset: PHAsset
        let decision: Decision
        var album: PHAssetCollection?
        /// For a group: every photo in it, and which were marked for deletion.
        var group: [PHAsset] = []
        var groupDeleted: Set<String> = []
        /// For a group: its photos that were further along in line, taken
        /// out when the group was sorted.
        var removedFromQueue: [PHAsset] = []

        /// Every photo this step sorted.
        var ids: Set<String> {
            group.isEmpty ? [asset.localIdentifier] : Set(group.map(\.localIdentifier))
        }
    }

    private var history: [Step] = []
    /// Photos like the current one: the rest of its burst, or shots taken
    /// moments apart. Empty when it has none.
    private(set) var currentGroup: [PHAsset] = []
    @ObservationIgnored private let similarFinder = SimilarFinder()
    @ObservationIgnored private var groupSearch: Task<Void, Never>?
    private var keptIDs: Set<String>
    /// Unsorted photos that aren't in the queue because they're outside the
    /// album being sorted. Keeps the library-wide progress right.
    private var unsortedElsewhere = 0
    private var pendingDeleteIDs: [String]

    let imageManager = PHCachingImageManager()

    private static let keptKey = "keptAssetIDs"
    private static let pendingKey = "pendingDeleteAssetIDs"
    private static let albumKey = "targetAlbumID"
    private static let sourceKey = "sourceAlbumID"
    private static let filedKey = "filedCount"
    private static let filedTotalKey = "filedTotal"
    private static let deletedKey = "deletedCount"

    init() {
        let defaults = UserDefaults.standard
        keptIDs = Set(defaults.stringArray(forKey: Self.keptKey) ?? [])
        pendingDeleteIDs = defaults.stringArray(forKey: Self.pendingKey) ?? []
        keptCount = keptIDs.count
        filedCount = defaults.integer(forKey: Self.filedKey)
        // Before the all-time total existed, the sorting count was the only
        // record of album adds, so start the total from it.
        filedTotal = defaults.object(forKey: Self.filedTotalKey) as? Int ?? filedCount
        deletedCount = defaults.integer(forKey: Self.deletedKey)
        if hasAccess { reload() }
    }

    var hasAccess: Bool {
        authorization == .authorized || authorization == .limited
    }

    var current: PHAsset? { index < queue.count ? queue[index] : nil }
    var next: PHAsset? { index + 1 < queue.count ? queue[index + 1] : nil }
    /// Photos left to sort in the album being sorted, or the whole library.
    var remaining: Int { max(queue.count - index, 0) }
    /// Photos left to sort in the whole library.
    var libraryRemaining: Int { remaining + unsortedElsewhere }
    var canUndo: Bool { !history.isEmpty }

    // MARK: - Progress

    /// Photos on the device that have been kept, filed or marked for deletion.
    var sortedCount: Int { max(totalPhotos - libraryRemaining, 0) }
    /// Sorted photos kept in place (not filed, not marked).
    var keptInPlaceCount: Int { max(sortedCount - toDelete.count - filedCount, 0) }
    /// Share of the library sorted, from 0 to 1.
    var progress: Double { totalPhotos == 0 ? 0 : Double(sortedCount) / Double(totalPhotos) }

    func requestAccess() async {
        authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if hasAccess { reload() }
    }

    func reload() {
        // Only show a loading screen the first time; later refreshes are silent.
        if totalPhotos == 0 { isLoading = true }
        loadsInProgress += 1
        loadAlbums()
        let excluded = keptIDs.union(pendingDeleteIDs)
        let pendingIDs = pendingDeleteIDs
        let order = effectiveOrder
        let kind = mediaKind
        let knownSizes = fileSizes
        let sourceID = UserDefaults.standard.string(forKey: Self.sourceKey)

        Task.detached(priority: .userInitiated) {
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: order == .oldest)]
            options.predicate = kind.predicate
            let result = PHAsset.fetchAssets(with: options)

            var assets: [PHAsset] = []
            assets.reserveCapacity(result.count)
            result.enumerateObjects { asset, _, _ in
                if !excluded.contains(asset.localIdentifier) { assets.append(asset) }
            }

            // Sorting one album: queue only its photos, and remember how many
            // unsorted photos are left elsewhere for the overall progress.
            var source: PHAssetCollection?
            var elsewhere = 0
            if let sourceID,
               let album = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [sourceID],
                                                                   options: nil).firstObject {
                let inAlbum = PHAsset.fetchAssets(in: album, options: options)
                var albumAssets: [PHAsset] = []
                inAlbum.enumerateObjects { asset, _, _ in
                    if !excluded.contains(asset.localIdentifier) { albumAssets.append(asset) }
                }
                elsewhere = max(assets.count - albumAssets.count, 0)
                assets = albumAssets
                source = album
            }
            if order == .random { assets.shuffle() }

            // Largest first needs every file's size, read from its resources.
            var sizes = knownSizes
            if order == .largest {
                for asset in assets where sizes[asset.localIdentifier] == nil {
                    sizes[asset.localIdentifier] = PhotoLibrary.fileSize(of: asset)
                }
                assets.sort { (sizes[$0.localIdentifier] ?? 0) > (sizes[$1.localIdentifier] ?? 0) }
            }

            let pending = PHAsset.fetchAssets(withLocalIdentifiers: pendingIDs, options: nil)
            var pendingAssets: [PHAsset] = []
            pending.enumerateObjects { asset, _, _ in pendingAssets.append(asset) }

            let loadedAssets = assets
            let loadedPending = pendingAssets
            let total = result.count
            let loadedSource = source
            let loadedElsewhere = elsewhere
            let loadedSizes = sizes
            await self.finishLoading(queue: loadedAssets, pending: loadedPending, total: total,
                                     source: loadedSource, elsewhere: loadedElsewhere,
                                     sizes: loadedSizes)
        }
    }

    private func finishLoading(queue assets: [PHAsset], pending pendingAssets: [PHAsset], total: Int,
                               source: PHAssetCollection?, elsewhere: Int, sizes: [String: Int64]) {
        totalPhotos = total
        fileSizes = sizes
        queue = assets
        sourceAlbum = source
        unsortedElsewhere = elsewhere
        // The album was deleted: go back to sorting the whole library.
        if source == nil { UserDefaults.standard.removeObject(forKey: Self.sourceKey) }
        index = 0
        history = []
        toDelete = pendingAssets
        // Drop IDs of photos that were deleted outside the app.
        pendingDeleteIDs = pendingAssets.map(\.localIdentifier)
        isLoading = false
        loadsInProgress = max(loadsInProgress - 1, 0)
        if loadsInProgress == 0, let photoID = pendingFrontPhotoID {
            pendingFrontPhotoID = nil
            moveToFront(photoID: photoID)
        }
        save()
        preheat()
        findGroup()
        refreshWidgets()
        measureVideos()
    }

    // MARK: - Opening from a widget

    /// Opens the sorting screen, starting with the given photo if it still
    /// needs sorting.
    func openForSorting(photoID: String?) {
        if let photoID {
            if loadsInProgress > 0 {
                pendingFrontPhotoID = photoID  // put first once loading finishes
            } else {
                moveToFront(photoID: photoID)
            }
        }
        sortRequested = true
    }

    private func moveToFront(photoID: String) {
        if let position = queue.indices.dropFirst(index).first(where: { queue[$0].localIdentifier == photoID }) {
            let asset = queue.remove(at: position)
            queue.insert(asset, at: index)
        } else if !keptIDs.contains(photoID), !pendingDeleteIDs.contains(photoID),
                  let asset = PHAsset.fetchAssets(withLocalIdentifiers: [photoID], options: nil).firstObject,
                  mediaKind.includes(asset.mediaType) {
            // Outside the album being sorted: sort it now, and stop counting
            // it with the photos left elsewhere.
            queue.insert(asset, at: index)
            unsortedElsewhere = max(unsortedElsewhere - 1, 0)
        }
        preheat()
        findGroup()
    }

    // MARK: - Decisions

    func decide(_ decision: Decision) {
        guard let asset = current else { return }
        var album: PHAssetCollection?
        switch decision {
        case .keep:
            keptIDs.insert(asset.localIdentifier)
        case .delete:
            toDelete.append(asset)
            pendingDeleteIDs.append(asset.localIdentifier)
        case .album:
            guard let target = targetAlbum else { return }
            album = target
            keptIDs.insert(asset.localIdentifier)
            filedCount += 1
            filedTotal += 1
            change(asset, in: target, adding: true)
        }
        history.append(Step(asset: asset, decision: decision, album: album))
        index += 1
        save()
        preheat()
        findGroup()
    }

    /// Sorts the current photo's whole group at once: the photos in
    /// `deleting` are marked for deletion and the rest are kept.
    func decideGroup(_ group: [PHAsset], deleting: Set<String>) {
        guard let asset = current,
              group.contains(where: { $0.localIdentifier == asset.localIdentifier }) else { return }
        let ids = Set(group.map(\.localIdentifier))

        // The group's other photos may be further along in line.
        var removed: [PHAsset] = []
        var position = index + 1
        while position < queue.count {
            if ids.contains(queue[position].localIdentifier) {
                removed.append(queue.remove(at: position))
            } else {
                position += 1
            }
        }

        for photo in group {
            let id = photo.localIdentifier
            if deleting.contains(id) {
                toDelete.append(photo)
                pendingDeleteIDs.append(id)
            } else {
                keptIDs.insert(id)
            }
        }
        history.append(Step(asset: asset, decision: .keep, group: group,
                            groupDeleted: deleting, removedFromQueue: removed))
        index += 1
        save()
        preheat()
        findGroup()
    }

    func undo() {
        guard let last = history.popLast() else { return }
        if !last.group.isEmpty {
            undoGroup(last)
            return
        }
        switch last.decision {
        case .keep:
            keptIDs.remove(last.asset.localIdentifier)
        case .delete:
            toDelete.removeAll { $0.localIdentifier == last.asset.localIdentifier }
            pendingDeleteIDs.removeAll { $0 == last.asset.localIdentifier }
        case .album:
            keptIDs.remove(last.asset.localIdentifier)
            filedCount = max(filedCount - 1, 0)
            filedTotal = max(filedTotal - 1, 0)
            if let album = last.album {
                change(last.asset, in: album, adding: false)
            }
        }
        index -= 1
        save()
        findGroup()
    }

    private func undoGroup(_ step: Step) {
        let ids = step.ids
        keptIDs.subtract(ids)
        toDelete.removeAll { ids.contains($0.localIdentifier) }
        pendingDeleteIDs.removeAll { ids.contains($0) }
        index -= 1
        queue.insert(contentsOf: step.removedFromQueue, at: min(index + 1, queue.count))
        save()
        preheat()
        findGroup()
    }

    // MARK: - Similar photos

    /// Looks for photos that go with the current one, in the background.
    private func findGroup() {
        groupSearch?.cancel()
        currentGroup = []
        // Only photos are grouped.
        guard let asset = current, asset.mediaType == .image else { return }
        let sorted = keptIDs.union(pendingDeleteIDs)
        let finder = similarFinder
        groupSearch = Task { [weak self] in
            let group = await Task.detached(priority: .userInitiated) {
                finder.group(for: asset, excluding: sorted)
            }.value
            guard !Task.isCancelled, let self,
                  self.current?.localIdentifier == asset.localIdentifier else { return }
            self.currentGroup = group
        }
    }

    /// Takes a photo out of the delete queue and marks it as kept.
    func rescue(_ asset: PHAsset) {
        toDelete.removeAll { $0.localIdentifier == asset.localIdentifier }
        pendingDeleteIDs.removeAll { $0 == asset.localIdentifier }
        keptIDs.insert(asset.localIdentifier)
        history.removeAll { $0.ids.contains(asset.localIdentifier) }
        save()
    }

    /// Deletes every queued photo. iOS asks for confirmation, and deleted
    /// photos go to Recently Deleted, where they stay for 30 days.
    func deleteQueued() async throws {
        let assets = toDelete
        guard !assets.isEmpty else { return }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
        let deleted = Set(assets.map(\.localIdentifier))
        toDelete.removeAll { deleted.contains($0.localIdentifier) }
        pendingDeleteIDs.removeAll { deleted.contains($0) }
        deletedCount += deleted.count
        // Burst frames other than the one iOS shows were never counted.
        let counted = assets.filter { $0.burstIdentifier == nil || $0.representsBurst }.count
        totalPhotos = max(totalPhotos - counted, 0)
        history.removeAll { !$0.ids.isDisjoint(with: deleted) }
        save()
        refreshWidgets()
    }

    /// Forgets all decisions, so every photo is shown again.
    func startOver() {
        // Photos marked for deletion stay marked, and the all-time totals stay.
        keptIDs = []
        filedCount = 0
        save()
        reload()
    }

    // MARK: - Storage

    /// Combined size of the photos in the library, in bytes, once measured.
    private(set) var librarySize: Int64?
    private(set) var isMeasuringSize = false

    /// Adds up the file size of every photo. PhotoKit has no total, so this
    /// reads each photo's resources, which takes a few seconds for a large
    /// library. The sizes are of full-size originals: with iCloud Photos set
    /// to optimize storage, some of them may be stored only in iCloud.
    func measureLibrarySize() {
        guard hasAccess, librarySize == nil, !isMeasuringSize else { return }
        isMeasuringSize = true

        Task.detached(priority: .utility) {
            var total: Int64 = 0
            let assets = PHAsset.fetchAssets(with: .image, options: nil)
            assets.enumerateObjects { asset, _, _ in
                total += PhotoLibrary.fileSize(of: asset)
            }
            let measured = total
            await self.finishMeasuring(measured)
        }
    }

    private func finishMeasuring(_ bytes: Int64) {
        librarySize = bytes
        isMeasuringSize = false
    }

    /// File sizes worked out so far, by photo ID.
    @ObservationIgnored private var fileSizes: [String: Int64] = [:]

    /// The size of one photo or video, in bytes. Remembered once known.
    func size(of asset: PHAsset) async -> Int64 {
        if let known = fileSizes[asset.localIdentifier] { return known }
        let size = await Task.detached(priority: .userInitiated) { PhotoLibrary.fileSize(of: asset) }.value
        fileSizes[asset.localIdentifier] = size
        return size
    }

    /// Adds up the sizes of a photo or video's files. PhotoKit has no
    /// public size, so this reads each resource's `fileSize`, checking
    /// first that it's there. Sizes are of full-size originals, some of
    /// which may be stored only in iCloud.
    nonisolated static func fileSize(of asset: PHAsset) -> Int64 {
        let selector = NSSelectorFromString("fileSize")
        var total: Int64 = 0
        for resource in PHAssetResource.assetResources(for: asset) where resource.responds(to: selector) {
            if let size = resource.value(forKey: "fileSize") as? NSNumber {
                total += size.int64Value
            }
        }
        return total
    }

    // MARK: - Videos

    /// How many videos are in the library and their combined size, for
    /// telling free users what Pare Pro would let them sort.
    private(set) var videoCount = 0
    private(set) var videoBytes: Int64?
    @ObservationIgnored private var isMeasuringVideos = false

    private func measureVideos() {
        guard hasAccess, !isMeasuringVideos else { return }
        // Measure again only when the number of videos has changed.
        let count = PHAsset.fetchAssets(with: .video, options: nil).count
        guard videoBytes == nil || count != videoCount else { return }
        isMeasuringVideos = true
        Task.detached(priority: .utility) {
            let videos = PHAsset.fetchAssets(with: .video, options: nil)
            var total: Int64 = 0
            videos.enumerateObjects { video, _, _ in total += PhotoLibrary.fileSize(of: video) }
            let count = videos.count
            let bytes = total
            await self.finishMeasuringVideos(count: count, bytes: bytes)
        }
    }

    private func finishMeasuringVideos(count: Int, bytes: Int64) {
        videoCount = count
        videoBytes = bytes
        isMeasuringVideos = false
    }

    // MARK: - Albums

    func loadAlbums() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "localizedTitle", ascending: true)]
        let result = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: options)
        var editable: [PHAssetCollection] = []
        result.enumerateObjects { album, _, _ in
            if album.canPerform(.addContent) { editable.append(album) }
        }
        albums = editable

        let savedID = UserDefaults.standard.string(forKey: Self.albumKey)
        targetAlbum = editable.first { $0.localIdentifier == savedID }
    }

    /// Chooses an album to sort, or nil for the whole library.
    func setSourceAlbum(_ album: PHAssetCollection?) {
        guard album?.localIdentifier != sourceAlbum?.localIdentifier else { return }
        UserDefaults.standard.set(album?.localIdentifier, forKey: Self.sourceKey)
        sourceAlbum = album
        reload()
    }

    /// Albums that can be sorted: Favorites, then the user's own albums.
    /// Apple's other smart albums, such as Screenshots, are left out.
    func sortableAlbums() -> [PHAssetCollection] {
        var result: [PHAssetCollection] = []
        PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .smartAlbumFavorites, options: nil)
            .enumerateObjects { album, _, _ in result.append(album) }
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "localizedTitle", ascending: true)]
        PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: options)
            .enumerateObjects { album, _, _ in result.append(album) }
        return result
    }

    /// What can be sorted in an album, newest first: photos, and videos
    /// with Pare Pro.
    func items(in album: PHAssetCollection) -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        options.predicate = mediaKind.predicate
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        return PHAsset.fetchAssets(in: album, options: options)
    }

    func setTargetAlbum(_ album: PHAssetCollection) {
        targetAlbum = album
        UserDefaults.standard.set(album.localIdentifier, forKey: Self.albumKey)
    }

    /// Creates an album in Photos and makes it the album a swipe up adds to.
    func createAlbum(named name: String) async throws {
        final class IDBox: @unchecked Sendable { var id: String? }
        let box = IDBox()
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
            box.id = request.placeholderForCreatedAssetCollection.localIdentifier
        }
        loadAlbums()
        if let id = box.id, let album = albums.first(where: { $0.localIdentifier == id }) {
            setTargetAlbum(album)
        }
    }

    private func change(_ asset: PHAsset, in album: PHAssetCollection, adding: Bool) {
        let title = album.localizedTitle ?? "the album"
        Task {
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    let request = PHAssetCollectionChangeRequest(for: album)
                    if adding {
                        request?.addAssets([asset] as NSArray)
                    } else {
                        request?.removeAssets([asset] as NSArray)
                    }
                }
            } catch {
                errorMessage = adding
                    ? "Couldn't add the photo to \(title). \(error.localizedDescription)"
                    : "Couldn't remove the photo from \(title). \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Helpers

    private func save() {
        keptCount = keptIDs.count
        let defaults = UserDefaults.standard
        defaults.set(Array(keptIDs), forKey: Self.keptKey)
        defaults.set(pendingDeleteIDs, forKey: Self.pendingKey)
        defaults.set(filedCount, forKey: Self.filedKey)
        defaults.set(filedTotal, forKey: Self.filedTotalKey)
        defaults.set(deletedCount, forKey: Self.deletedKey)
        saveWidgetCounts()
    }

    static let cardImageSize = CGSize(width: 1200, height: 1200)

    /// Starts loading the next few photos so swiping feels instant.
    private func preheat() {
        let upcoming = Array(queue[min(index, queue.count)..<min(index + 5, queue.count)])
        imageManager.startCachingImages(for: upcoming, targetSize: Self.cardImageSize,
                                        contentMode: .aspectFit, options: Self.imageOptions)
    }

    static let imageOptions: PHImageRequestOptions = {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true  // fetch iCloud originals when needed
        options.resizeMode = .fast
        return options
    }()
}
