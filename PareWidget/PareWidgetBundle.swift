import SwiftUI
import WidgetKit

@main
struct PareWidgetBundle: WidgetBundle {
    var body: some Widget {
        ProgressWidget()
        UpNextWidget()
    }
}

extension WidgetSnapshot {
    /// Sample numbers for the widget gallery before Pare has saved any.
    static let sample = WidgetSnapshot(totalPhotos: 8_412, sortedCount: 5_216, leftToSort: 3_196,
                                       deleted: 1_874, addedToAlbums: 312)
}
