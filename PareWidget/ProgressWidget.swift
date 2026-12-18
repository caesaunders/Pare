import SwiftUI
import WidgetKit

/// How much of the library is sorted, on the Home Screen or Lock Screen.
struct ProgressWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.progressKind, provider: ProgressProvider()) { entry in
            ProgressWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Progress")
        .description("See how much of your photo library you've sorted.")
        .supportedFamilies([.systemSmall, .systemMedium,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct ProgressEntry: TimelineEntry {
    let date: Date
    /// Nil until Pare has been opened and has saved its counts.
    let snapshot: WidgetSnapshot?
}

struct ProgressProvider: TimelineProvider {
    func placeholder(in context: Context) -> ProgressEntry {
        ProgressEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (ProgressEntry) -> Void) {
        let saved = WidgetSnapshot.load()
        completion(ProgressEntry(date: .now, snapshot: saved ?? (context.isPreview ? .sample : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ProgressEntry>) -> Void) {
        // The counts only change in the app, which reloads the widget itself.
        let entry = ProgressEntry(date: .now, snapshot: WidgetSnapshot.load())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct ProgressWidgetView: View {
    let snapshot: WidgetSnapshot?

    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot, snapshot.totalPhotos > 0 {
                switch family {
                case .accessoryCircular: circular(snapshot)
                case .accessoryRectangular: rectangular(snapshot)
                case .accessoryInline: inline(snapshot)
                case .systemMedium: medium(snapshot)
                default: small(snapshot)
                }
            } else {
                empty
            }
        }
        .tint(Color(.systemBlue))
        .containerBackground(for: .widget) { Color(.systemBackground) }
    }

    // MARK: - Home Screen

    private func small(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Pare", systemImage: "photo.on.rectangle.angled")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
            Spacer(minLength: 0)
            Text("\(snapshot.percent)%")
                .font(.system(size: 40, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            ProgressView(value: snapshot.progress)
            Text(leftText(snapshot))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func medium(_ snapshot: WidgetSnapshot) -> some View {
        HStack(spacing: 14) {
            small(snapshot)
                .frame(width: 100)
            VStack(spacing: 10) {
                row("photo.on.rectangle", "Left to Sort", snapshot.leftToSort)
                row("trash", "Deleted", snapshot.deleted)
                row("rectangle.stack", "Added to Albums", snapshot.addedToAlbums)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func row(_ symbol: String, _ title: String, _ count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 20)
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 4)
            Text(count.formatted())
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            if family == .accessoryInline {
                Text("Open Pare")
            } else if family == .accessoryCircular {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.title2)
            } else if family == .accessoryRectangular {
                Text("Pare").font(.headline)
                Text("Open Pare to see your progress.")
                    .font(.caption)
            } else {
                Label("Pare", systemImage: "photo.on.rectangle.angled")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
                Spacer(minLength: 0)
                Text("Open Pare to see your progress here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: family == .accessoryCircular ? .center : .leading)
    }

    // MARK: - Lock Screen

    private func circular(_ snapshot: WidgetSnapshot) -> some View {
        Gauge(value: snapshot.progress) {
            Image(systemName: "photo.on.rectangle.angled")
        } currentValueLabel: {
            Text("\(snapshot.percent)")
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
        .accessibilityLabel("Pare, \(snapshot.percent)% sorted")
    }

    private func rectangular(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Pare")
                .font(.headline)
                .widgetAccentable()
            Gauge(value: snapshot.progress) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
            Text("\(snapshot.percent)% sorted · \(leftText(snapshot))")
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inline(_ snapshot: WidgetSnapshot) -> some View {
        Label("\(snapshot.percent)% of photos sorted", systemImage: "photo.on.rectangle.angled")
    }

    private func leftText(_ snapshot: WidgetSnapshot) -> String {
        snapshot.leftToSort == 0 ? "All sorted" : "\(snapshot.leftToSort.formatted()) left"
    }
}
