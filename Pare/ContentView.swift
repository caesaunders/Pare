import Photos
import SwiftUI

struct ContentView: View {
    @Environment(PhotoLibrary.self) private var library
    @AppStorage(AppSettings.onboardingKey) private var hasCompletedOnboarding = false
    /// Set when onboarding ends, so the app goes straight into sorting.
    @State private var startSortingOnLaunch = false

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            if !hasCompletedOnboarding {
                OnboardingView {
                    startSortingOnLaunch = library.hasAccess && library.remaining > 0
                    withAnimation { hasCompletedOnboarding = true }
                }
                .transition(.opacity)
            } else if !library.hasAccess {
                accessView
            } else if library.isLoading {
                VStack(spacing: Theme.Spacing.sm) {
                    ProgressView()
                    Text("Loading your photos")
                        .textStyle(.caption)
                        .foregroundStyle(Theme.inkMuted)
                }
            } else {
                NavigationStack {
                    HomeView(startSorting: startSortingOnLaunch)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .tint(Theme.primary)
        .alert("Something went wrong", isPresented: Binding(
            get: { library.errorMessage != nil },
            set: { if !$0 { library.errorMessage = nil } }
        )) {
            Button("OK") { library.errorMessage = nil }
        } message: {
            Text(library.errorMessage ?? "")
        }
    }

    // MARK: - Access

    @ViewBuilder
    private var accessView: some View {
        if library.authorization == .notDetermined {
            hero(
                title: "Tidy up your photos.",
                message: "Swipe right to keep a photo, left to delete it. Nothing is deleted until you review your choices.",
                action: "Allow Photo Access"
            ) {
                Task { await library.requestAccess() }
            }
        } else {
            hero(
                title: "Photo access is off.",
                message: "Turn on full photo access for Pare in Settings to start.",
                action: "Open Settings"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        }
    }

    /// A centered headline, one line of copy and a single blue pill.
    private func hero(title: String, message: String, action: String,
                      perform: @escaping () -> Void) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Text(title)
                .textStyle(.display)
            Text(message)
                .textStyle(.body)
                .foregroundStyle(Theme.inkMuted)
            Button(action, action: perform)
                .buttonStyle(PillButtonStyle())
                .padding(.top, Theme.Spacing.sm)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Theme.Spacing.xl)
    }
}
