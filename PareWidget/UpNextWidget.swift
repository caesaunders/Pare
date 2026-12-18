import SwiftUI
import UIKit
import WidgetKit

/// A photo still waiting to be sorted. Tapping it opens Pare with that
/// photo first. The photo changes every hour.
struct UpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.upNextKind, provider: UpNextProvider()) { entry in
            UpNextWidgetView(entry: entry)
        }
        .configurationDisplayName("Up Next")
        .description("A photo waiting to be sorted. Tap it to sort it in Pare.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct UpNextEntry: TimelineEntry {
    enum State {
        /// Pare hasn't saved anything yet.
        case notSetUp
        /// Every photo is sorted.
        case allSorted
        case photo(id: String, image: UIImage)
    }

    let date: Date
    let state: State
}

struct UpNextProvider: TimelineProvider {
    /// Photos per timeline. Each is held in memory, so this stays small.
    private let photosPerTimeline = 3

    func placeholder(in context: Context) -> UpNextEntry {
        UpNextEntry(date: .now, state: .allSorted)
    }

    func getSnapshot(in context: Context, completion: @escaping (UpNextEntry) -> Void) {
        completion(entries(startingAt: .now).first ?? UpNextEntry(date: .now, state: .notSetUp))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UpNextEntry>) -> Void) {
        let entries = entries(startingAt: .now)
        // With photos, ask for the next set after the last one; otherwise
        // wait for the app to reload the widget.
        let hasPhotos = entries.contains { if case .photo = $0.state { true } else { false } }
        completion(Timeline(entries: entries, policy: hasPhotos ? .atEnd : .never))
    }

    private func entries(startingAt start: Date) -> [UpNextEntry] {
        guard let snapshot = WidgetSnapshot.load() else {
            return [UpNextEntry(date: start, state: .notSetUp)]
        }
        guard !snapshot.upNext.isEmpty, let directory = WidgetShared.upNextDirectory else {
            return [UpNextEntry(date: start, state: snapshot.leftToSort == 0 ? .allSorted : .notSetUp)]
        }

        // Start at a different photo each hour so later timelines move on.
        let hour = Calendar.current.component(.hour, from: start)
        let photos = snapshot.upNext
        var entries: [UpNextEntry] = []
        for step in 0..<min(photosPerTimeline, photos.count) {
            let photo = photos[(hour + step) % photos.count]
            guard let image = UIImage(contentsOfFile: directory.appending(path: photo.file).path()) else { continue }
            let date = Calendar.current.date(byAdding: .hour, value: step, to: start) ?? start
            entries.append(UpNextEntry(date: date, state: .photo(id: photo.id, image: image)))
        }
        return entries.isEmpty ? [UpNextEntry(date: start, state: .notSetUp)] : entries
    }
}

struct UpNextWidgetView: View {
    let entry: UpNextEntry

    var body: some View {
        switch entry.state {
        case .photo(let id, let image):
            photoView(image)
                .widgetURL(WidgetShared.sortURL(photoID: id))
        case .allSorted:
            message(symbol: "checkmark.circle", text: "All caught up. Every photo is sorted.")
        case .notSetUp:
            message(symbol: "photo.on.rectangle.angled", text: "Open Pare to see photos waiting to be sorted.")
        }
    }

    private func photoView(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Spacer(minLength: 0)
            Text("Up Next")
                .font(.caption.weight(.semibold))
            Text("Tap to sort")
                .font(.caption2)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 2)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .containerBackground(for: .widget) {
            ZStack(alignment: .bottom) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                // Keeps the label readable on bright photos.
                LinearGradient(colors: [.clear, .black.opacity(0.45)],
                               startPoint: .center, endPoint: .bottom)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Up next in Pare. Tap to sort this photo.")
    }

    private func message(symbol: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color(.systemBlue))
            Spacer(minLength: 0)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color(.systemBackground) }
    }
}
