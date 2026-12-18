import Foundation

/// Names and links shared by the app and its widgets.
enum WidgetShared {
    /// The App Group both the app and the widget extension belong to.
    static let appGroup = "group.com.placeholder.pare"

    static let progressKind = "ProgressWidget"
    static let upNextKind = "UpNextWidget"

    /// Where the app saves the small copies of photos the Up Next widget shows.
    static var upNextDirectory: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: "UpNext", directoryHint: .isDirectory)
    }

    /// Opens Pare's sorting screen, starting with the given photo if there is one.
    static func sortURL(photoID: String? = nil) -> URL {
        var components = URLComponents()
        components.scheme = "pare"
        components.host = "sort"
        if let photoID {
            components.queryItems = [URLQueryItem(name: "photo", value: photoID)]
        }
        return components.url!
    }

    /// Whether a link opened the app to sort, and with which photo first.
    static func sortRequest(from url: URL) -> (isSort: Bool, photoID: String?) {
        guard url.scheme == "pare", url.host == "sort" else { return (false, nil) }
        let photoID = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "photo" }?.value
        return (true, photoID)
    }
}

/// What the widgets show, saved by the app in the shared App Group.
struct WidgetSnapshot: Codable, Equatable {
    /// A photo waiting to be sorted, saved as a small JPEG for the widget.
    struct Photo: Codable, Equatable {
        /// The photo's PhotoKit identifier, for opening it in Pare.
        var id: String
        /// The file name in `WidgetShared.upNextDirectory`.
        var file: String
    }

    var totalPhotos = 0
    var sortedCount = 0
    var leftToSort = 0
    var deleted = 0
    var addedToAlbums = 0
    var upNext: [Photo] = []

    var progress: Double {
        totalPhotos == 0 ? 0 : min(Double(sortedCount) / Double(totalPhotos), 1)
    }

    /// Rounded down, so the widget only says 100% when everything is sorted.
    var percent: Int { Int((progress * 100).rounded(.down)) }

    private static let key = "widgetSnapshot"

    static func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: WidgetShared.appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: WidgetShared.appGroup)?.set(data, forKey: Self.key)
    }
}
