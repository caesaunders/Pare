import Photos
import SwiftUI

/// Shows every photo marked for deletion. Tap one to keep it after all,
/// then delete the rest in one go.
struct ReviewView: View {
    @Environment(PhotoLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var isDeleting = false
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: Theme.Spacing.xs)]

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                if library.toDelete.isEmpty {
                    emptyState
                } else {
                    grid
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .tint(Theme.primary)
        .safeAreaInset(edge: .bottom) {
            if !library.toDelete.isEmpty { stickyBar }
        }
        .alert("Couldn't delete photos", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        ZStack {
            Text("Marked for deletion")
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

    private var grid: some View {
        ScrollView {
            Text("Tap a photo to keep it.")
                .textStyle(.caption)
                .foregroundStyle(Theme.inkMuted)
                .padding(.bottom, Theme.Spacing.sm)

            LazyVGrid(columns: columns, spacing: Theme.Spacing.xs) {
                ForEach(library.toDelete, id: \.localIdentifier) { asset in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { library.rescue(asset) }
                    } label: {
                        Theme.surface
                            .aspectRatio(1, contentMode: .fit)
                            .overlay {
                                AssetImage(asset: asset,
                                           targetSize: CGSize(width: 300, height: 300),
                                           contentMode: .fill)
                            }
                            .overlay(alignment: .bottomTrailing) {
                                if asset.mediaType == .video { VideoLengthLabel(asset: asset) }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityLabel("Keep this photo")
                }
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.bottom, Theme.Spacing.lg)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Spacing.md) {
            Text("Nothing to delete.")
                .textStyle(.display)
            Text("Photos you swipe left on will appear here.")
                .textStyle(.body)
                .foregroundStyle(Theme.inkMuted)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Theme.Spacing.xl)
        .frame(maxHeight: .infinity)
    }

    /// Frosted bar pinned to the bottom: the count on the left, the one action on the right.
    private var stickyBar: some View {
        let count = library.toDelete.count
        return HStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count.formatted()) photo\(count == 1 ? "" : "s")")
                    .textStyle(.bodyStrong)
                Text("Kept in Recently Deleted for 30 days")
                    .textStyle(.finePrint)
                    .foregroundStyle(Theme.inkMuted)
            }
            Spacer()
            Button {
                Task { await delete() }
            } label: {
                if isDeleting {
                    ProgressView().tint(.white)
                } else {
                    Text("Delete")
                }
            }
            .buttonStyle(PillButtonStyle(kind: .destructive))
            .disabled(isDeleting)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.sm)
        .frame(minHeight: 64)
        .background(Theme.canvas.opacity(0.8))
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Theme.hairline.frame(height: 1)
        }
    }

    private func delete() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await library.deleteQueued()
            dismiss()
        } catch {
            // The user tapped "Don't Allow" on the system prompt: keep the queue as it is.
            let nsError = error as NSError
            if !(nsError.domain == PHPhotosErrorDomain && nsError.code == PHPhotosError.userCancelled.rawValue) {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// The system-wide press feedback: shrink to 95%.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
