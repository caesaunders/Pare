import Photos
import SwiftUI

/// The landing page, built from standard iOS parts so it feels like opening
/// the Photos app: a large title, an edge-to-edge grid of photos still to
/// sort, then sections with the progress and a Utilities-style list of counts.
struct HomeView: View {
    /// Opens the swiping screen as soon as the page appears, after onboarding.
    var startSorting = false

    @Environment(PhotoLibrary.self) private var library
    @Environment(ProStore.self) private var pro
    @State private var showingPaywall = false
    /// Why the paywall was opened, when it was for a particular feature.
    @State private var paywallMessage: String?
    @AppStorage(AppSettings.dailyGoalKey) private var dailyGoal = AppSettings.defaultDailyGoal
    @State private var showingGoalPicker = false
    @State private var sorting = false
    @State private var showingReview = false
    @State private var showingAlbumPicker = false
    @State private var showingSortFrom = false
    @State private var confirmingReset = false
    @State private var hasAppeared = false

    private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 4)
    private let gridLimit = 24

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                photoGrid
                VStack(alignment: .leading, spacing: 32) {
                    progressSection
                    countsSection
                    sortingSection
                }
                .padding(.horizontal)
                .padding(.top, 28)
                .padding(.bottom, 24)
            }
        }
        .background(Color(.systemBackground))
        .tint(Color(.systemBlue))  // the standard iOS blue, as in Photos
        .navigationTitle("Pare")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { optionsMenu }
        .safeAreaInset(edge: .bottom) { sortButton }
        .navigationDestination(isPresented: $sorting) {
            SortView()
        }
        .sheet(isPresented: $showingReview) {
            ReviewView()
        }
        .sheet(isPresented: $showingAlbumPicker) {
            AlbumPickerView()
        }
        .sheet(isPresented: $showingSortFrom) {
            SortFromPickerView()
        }
        .fullScreenCover(isPresented: $showingPaywall) {
            PaywallView(onClose: { showingPaywall = false }, message: paywallMessage)
        }
        .sheet(isPresented: $showingGoalPicker) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How many photos do you want to sort each day?")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        GoalPicker(goal: $dailyGoal)
                    }
                    .padding()
                }
                .navigationTitle("Daily Goal")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingGoalPicker = false }
                    }
                }
            }
            .tint(Color(.systemBlue))
            .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Show kept photos again?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Show Kept Photos Again") { library.startOver() }
        } message: {
            Text("Photos you kept or added to albums will come back to be sorted. Your albums, photos marked for deletion and your Deleted and Added to albums totals aren't changed.")
        }
        .onAppear {
            // Coming back from sorting: pick up photos taken or deleted meanwhile.
            if hasAppeared {
                library.reload()
            } else if startSorting {
                sorting = true
            }
            hasAppeared = true
            openSortingIfRequested()
        }
        .onChange(of: library.sortRequested) { openSortingIfRequested() }
    }

    /// Opens the sorting screen when a widget asked for it.
    private func openSortingIfRequested() {
        guard library.sortRequested else { return }
        library.sortRequested = false
        sorting = true
    }

    // MARK: - Photo grid

    private var upNext: [PHAsset] {
        Array(library.queue.dropFirst(library.index).prefix(gridLimit))
    }

    private var photoGrid: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: gridColumns, spacing: 2) {
                ForEach(upNext, id: \.localIdentifier) { asset in
                    Button {
                        sorting = true
                    } label: {
                        Color(.secondarySystemBackground)
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                AssetImage(asset: asset,
                                           targetSize: CGSize(width: 250, height: 250),
                                           contentMode: .fill)
                            }
                            .overlay(alignment: .bottomTrailing) {
                                if asset.mediaType == .video { VideoLengthLabel(asset: asset) }
                            }
                            .clipped()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(asset.mediaType == .video ? "Video to sort" : "Photo to sort")
                }
            }

            Text(gridCaption)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    private var sourceTitle: String? {
        library.sourceAlbum.map { $0.localizedTitle ?? "Album" }
    }

    private var kind: PhotoLibrary.MediaKind { library.mediaKind }

    private var gridCaption: String {
        if let sourceTitle {
            return library.remaining == 0
                ? "\(sourceTitle) Sorted"
                : "\(library.remaining.formatted()) \(kind.title) to Sort in \(sourceTitle)"
        }
        if library.remaining == 0 { return "All \(library.totalPhotos.formatted()) \(kind.title) Sorted" }
        return "\(library.remaining.formatted()) \(kind.title) to Sort"
    }

    // MARK: - Progress

    private var percent: Int {
        // Round down so the page only says 100% when every photo is sorted.
        Int((library.progress * 100).rounded(.down))
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Progress")
            Text("\(percent)%")
                .font(.system(size: 48, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(percent)))
            ProgressView(value: library.progress)
            Text("\(library.sortedCount.formatted()) of \(library.totalPhotos.formatted()) \(kind.noun) on this \(UIDevice.current.model) sorted")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .animation(.easeOut(duration: 0.4), value: library.progress)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Counts

    private var countsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Summary")
            VStack(spacing: 0) {
                UtilityRow(symbol: "photo.on.rectangle", title: "Left to Sort", count: library.libraryRemaining)
                UtilityRow(symbol: "heart", title: "Kept", count: library.keptInPlaceCount)
                UtilityRow(symbol: "rectangle.stack", title: "Added to Albums", count: library.filedTotal)
                UtilityRow(symbol: "trash", title: "Deleted", count: library.deletedCount, showsDivider: false)
            }
        }
    }

    private var sortingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Sorting")
            VStack(spacing: 0) {
                Button {
                    showingSortFrom = true
                } label: {
                    UtilityRow(symbol: "photo.on.rectangle.angled", title: "Sort From",
                               detail: sourceTitle ?? "All Photos", showsChevron: true)
                }
                .buttonStyle(.plain)

                includeRow

                Button {
                    showingReview = true
                } label: {
                    UtilityRow(symbol: "trash.circle", title: "Marked for Deletion",
                               count: library.toDelete.count, showsChevron: true)
                }
                .buttonStyle(.plain)
                .disabled(library.toDelete.isEmpty)

                if !pro.isPro {
                    Button {
                        openPaywall()
                    } label: {
                        UtilityRow(symbol: "sparkles", title: "Pare Pro",
                                   detail: "Upgrade", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showingGoalPicker = true
                } label: {
                    UtilityRow(symbol: "target", title: "Daily Goal",
                               detail: "\(dailyGoal) a day", showsChevron: true)
                }
                .buttonStyle(.plain)

                Button {
                    showingAlbumPicker = true
                } label: {
                    UtilityRow(symbol: "arrow.up.square", title: "Add to Album",
                               detail: library.targetAlbum?.localizedTitle ?? "None",
                               showsChevron: true, showsDivider: false)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// What to sort. With Pro, a menu of photos, videos or both; without
    /// it, a row that says how many videos there are and opens the paywall.
    @ViewBuilder
    private var includeRow: some View {
        if pro.isPro {
            Menu {
                includePicker
            } label: {
                UtilityRow(symbol: "square.stack", title: "Include",
                           detail: kind.title, showsChevron: true)
            }
            .buttonStyle(.plain)
        } else if library.videoCount > 0 {
            Button {
                openPaywall(message: "You have \(videoSummary). Sort them with Pare Pro, biggest first.")
            } label: {
                UtilityRow(symbol: "video", title: "Videos", detail: videoSummary,
                           showsChevron: true, badge: "PRO")
            }
            .buttonStyle(.plain)
        }
    }

    private var includePicker: some View {
        Picker("Include", selection: Binding(get: { library.mediaKind },
                                             set: { library.mediaKind = $0 })) {
            ForEach(PhotoLibrary.MediaKind.allCases) { Text($0.title).tag($0) }
        }
    }

    /// "312 videos, 18.2 GB", or just the count while the size is measured.
    private var videoSummary: String {
        let count = library.videoCount == 1 ? "1 video" : "\(library.videoCount.formatted()) videos"
        guard let bytes = library.videoBytes, bytes > 0 else { return count }
        return "\(count), \(bytes.formatted(.byteCount(style: .file)))"
    }

    private func openPaywall(message: String? = nil) {
        paywallMessage = message
        showingPaywall = true
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Toolbar and button

    private var optionsMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Order", selection: Binding(get: { library.sortOrder },
                                                   set: { library.sortOrder = $0 })) {
                    ForEach(PhotoLibrary.SortOrder.allCases.filter { pro.isPro || !$0.needsPro }) {
                        Text($0.rawValue).tag($0)
                    }
                }
                if pro.isPro {
                    Menu {
                        includePicker
                    } label: {
                        Label {
                            Text("Include")
                            Text(kind.title)
                        } icon: {
                            Image(systemName: "square.stack")
                        }
                    }
                } else {
                    Button {
                        openPaywall(message: "Sort your biggest photos first and free up space faster with Pare Pro.")
                    } label: {
                        Label {
                            Text("Largest First")
                            Text("Pare Pro")
                        } icon: {
                            Image(systemName: "lock")
                        }
                    }
                }
                // Named like the rows on the page, with the current choice below.
                Button {
                    showingSortFrom = true
                } label: {
                    Label {
                        Text("Sort From")
                        Text(sourceTitle ?? "All Photos")
                    } icon: {
                        Image(systemName: "photo.on.rectangle.angled")
                    }
                }
                Button {
                    showingAlbumPicker = true
                } label: {
                    Label {
                        Text("Add to Album")
                        Text(library.targetAlbum?.localizedTitle ?? "None")
                    } icon: {
                        Image(systemName: "arrow.up.square")
                    }
                }
                Divider()
                Button("Show Kept Photos Again", systemImage: "arrow.counterclockwise") {
                    confirmingReset = true
                }
                .disabled(library.keptCount == 0)
                #if DEBUG
                Divider()
                Toggle("Pare Pro (Debug Only)", systemImage: "hammer",
                       isOn: Binding(get: { pro.debugPro }, set: { pro.debugPro = $0 }))
                #endif
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("Options")
        }
    }

    /// Always-visible call to action pinned to the bottom of the page.
    private var sortButton: some View {
        let finished = library.remaining == 0
        let title = finished ? (sourceTitle == nil ? "All \(kind.title) Sorted" : "Album Sorted")
            : library.sortedCount == 0 ? "Start Sorting" : "Continue Sorting"

        return VStack(spacing: 6) {
            Button {
                sorting = true
            } label: {
                Label(title, systemImage: finished ? "checkmark" : "rectangle.stack.fill")
                    .font(.headline)
                    .foregroundStyle(finished ? Color.secondary : Color.white)
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(finished)

            if !finished {
                Text(sourceTitle.map { "\(library.remaining.formatted()) \(kind.noun) left in \($0)" }
                     ?? "\(library.remaining.formatted()) \(kind.noun) left")
                    .lineLimit(1)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(library.remaining)))
            }
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

/// A row like the Photos app's Utilities list: a blue icon, a title and a
/// gray count or detail on the right.
private struct UtilityRow: View {
    let symbol: String
    let title: String
    var count: Int? = nil
    var detail: String? = nil
    var showsChevron = false
    var showsDivider = true
    /// A small label after the title, such as "PRO".
    var badge: String? = nil

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 20))
                .foregroundStyle(.tint)
                .frame(width: 28)
            Text(title)
                .font(.body)
                .foregroundStyle(isEnabled ? .primary : .secondary)
            if let badge {
                Text(badge)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.tint, in: Capsule())
            }
            Spacer(minLength: 8)
            if let count {
                Text(count.formatted())
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(count)))
            }
            if let detail {
                Text(detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if showsDivider {
                Divider().padding(.leading, 42)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
