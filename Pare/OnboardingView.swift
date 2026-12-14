import Photos
import SwiftUI

/// First-run flow: explains Pare, asks for photo access, shows the size of
/// the library, and has the user set a daily goal with a plan to finish.
struct OnboardingView: View {
    /// Called when the user finishes the last step.
    let onFinish: () -> Void

    @Environment(PhotoLibrary.self) private var library
    @Environment(ProStore.self) private var pro
    @AppStorage(AppSettings.dailyGoalKey) private var dailyGoal = AppSettings.defaultDailyGoal

    enum Step: Int, CaseIterable {
        case welcome, howItWorks, access, library, goal, plan, paywall

        /// Steps shown with page dots; the paywall is a screen of its own.
        static var dotted: [Step] { allCases.filter { $0 != .paywall } }
    }

    @State private var step: Step = .welcome
    @State private var movingForward = true

    var body: some View {
        ZStack {
            if step == .paywall {
                PaywallView(onClose: onFinish)
                    .transition(.move(edge: .bottom))
            } else {
                steps
            }
        }
        .animation(.easeInOut(duration: 0.3), value: step == .paywall)
    }

    private var steps: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geo in
                ScrollView {
                    content
                        .padding(.horizontal, 24)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .id(step)
            .transition(.asymmetric(
                insertion: .move(edge: movingForward ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: movingForward ? .leading : .trailing).combined(with: .opacity)
            ))
            bottomButtons
        }
        .background(Color(.systemBackground))
        .foregroundStyle(Color(.label))
        .tint(Color(.systemBlue))
    }

    // MARK: - Navigation

    private func go(to next: Step) {
        movingForward = next.rawValue > step.rawValue
        withAnimation(.easeInOut(duration: 0.3)) { step = next }
    }

    private func advance() {
        // Pro users have nothing to buy, so they skip the paywall.
        if step == .plan && pro.isPro {
            onFinish()
        } else if let next = Step(rawValue: step.rawValue + 1) {
            go(to: next)
        } else {
            onFinish()
        }
    }

    private var topBar: some View {
        HStack {
            if step != .welcome {
                Button {
                    if let previous = Step(rawValue: step.rawValue - 1) { go(to: previous) }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Back")
            }
            Spacer()
        }
        .overlay {
            // Page dots, like the ones under a paged view.
            HStack(spacing: 6) {
                ForEach(Step.dotted, id: \.self) { item in
                    Capsule()
                        .fill(item == step ? Color.primary : Color.secondary.opacity(0.3))
                        .frame(width: item == step ? 18 : 6, height: 6)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: step)
            .accessibilityElement()
            .accessibilityLabel("Step \(step.rawValue + 1) of \(Step.dotted.count)")
        }
        .frame(height: 44)
        .padding(.horizontal, 8)
    }

    // MARK: - Steps

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcome
        case .howItWorks: howItWorks
        case .access: access
        case .library: librarySize
        case .goal: goalStep
        case .plan: plan
        case .paywall: EmptyView()  // shown full screen in `body`
        }
    }

    private var welcome: some View {
        StepLayout(
            symbol: "photo.stack",
            title: "Welcome to Pare",
            message: "Sort your photo library a few minutes a day. Keep what matters and clear out the rest."
        )
    }

    private var howItWorks: some View {
        VStack(spacing: 28) {
            SwipeDemo()
                .frame(height: 220)
            VStack(spacing: 10) {
                Text("Swipe to sort")
                    .font(.largeTitle.bold())
                Text("One photo at a time.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 16) {
                GestureRow(symbol: "heart.fill", color: .green,
                           title: "Swipe right to keep", detail: "It stays where it is.")
                GestureRow(symbol: "trash.fill", color: .red,
                           title: "Swipe left to delete", detail: "Nothing is deleted until you review and confirm.")
                GestureRow(symbol: "folder.fill", color: .blue,
                           title: "Swipe up to add to an album", detail: "It's kept and added to the album you choose.")
            }
        }
        .multilineTextAlignment(.center)
    }

    private var access: some View {
        VStack(spacing: 20) {
            StepLayout(
                symbol: "photo.on.rectangle.angled",
                title: "Allow access to your photos",
                message: "Pare needs full access to show your photos and delete the ones you choose. Your photos never leave your \(UIDevice.current.model)."
            )
            if library.hasAccess {
                Label("Access allowed", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.green)
            } else if library.authorization == .denied || library.authorization == .restricted {
                Text("Photo access is turned off. You can turn it on in Settings.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    @ViewBuilder
    private var librarySize: some View {
        if library.isLoading {
            VStack(spacing: 16) {
                ProgressView()
                Text("Counting your photos…")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 12) {
                Text(library.totalPhotos.formatted())
                    .font(.system(size: 72, weight: .bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(library.totalPhotos == 1 ? "photo in your library" : "photos in your library")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                if library.totalPhotos > 0 {
                    storageRow
                        .padding(.top, 20)
                }
                Text(libraryMessage)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }
    }

    /// How much space the photos take up at full size, measured in the background.
    private var storageRow: some View {
        HStack(spacing: 14) {
            Image(systemName: "internaldrive")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text("Library size")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let size = library.librarySize {
                    Text("About \(size.formatted(.byteCount(style: .file)))")
                        .font(.title2.bold())
                        .monospacedDigit()
                        .contentTransition(.numericText())
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Measuring…")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 34)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .animation(.easeOut(duration: 0.3), value: library.librarySize)
        .onAppear { library.measureLibrarySize() }
    }

    private var libraryMessage: String {
        if library.totalPhotos == 0 { return "Take some photos, then come back to sort them." }
        if library.remaining == 0 { return "Every photo is already sorted." }
        if library.sortedCount > 0 { return "\(library.remaining.formatted()) of them are left to sort." }
        return "Let's make a plan to get through them."
    }

    private var goalStep: some View {
        VStack(spacing: 24) {
            VStack(spacing: 10) {
                Text("Set a daily goal")
                    .font(.largeTitle.bold())
                Text("How many photos do you want to sort each day? You can change this anytime.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            GoalPicker(goal: $dailyGoal)
        }
    }

    private var plan: some View {
        let days = AppSettings.days(toSort: library.remaining, atGoal: dailyGoal)
        return VStack(spacing: 16) {
            Image(systemName: "calendar")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .padding(.bottom, 8)
            Text("Your plan")
                .font(.largeTitle.bold())
            if days == 0 {
                Text("There's nothing left to sort. New photos will show up here as you take them.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            } else {
                Text(finishDateText(days: days))
                    .font(.title.bold())
                    .foregroundStyle(.tint)
                Text("At \(dailyGoal) photos a day, you'll sort all \(library.remaining.formatted()) photos in \(days == 1 ? "1 day" : "\(days.formatted()) days"). That's about \(AppSettings.minutes(forPhotos: dailyGoal)) min a day.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func finishDateText(days: Int) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        // Today counts as the first day.
        let finish = calendar.date(byAdding: .day, value: days - 1, to: today) ?? today
        if days == 1 { return "Done today" }
        let sameYear = calendar.component(.year, from: finish) == calendar.component(.year, from: today)
        let date = sameYear
            ? finish.formatted(.dateTime.month(.wide).day())
            : finish.formatted(.dateTime.month(.wide).day().year())
        return "Done by \(date)"
    }

    // MARK: - Buttons

    private var primaryTitle: String {
        switch step {
        case .welcome: "Get Started"
        case .access:
            if library.hasAccess { "Continue" }
            else if library.authorization == .notDetermined { "Allow Access" }
            else { "Open Settings" }
        case .plan: pro.isPro ? "Start Sorting" : "Continue"
        default: "Continue"
        }
    }

    private var bottomButtons: some View {
        VStack(spacing: 4) {
            Button {
                primaryAction()
            } label: {
                Text(primaryTitle)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(step == .library && library.isLoading)

            // With access turned off, let the user go on; the app asks again later.
            if step == .access && (library.authorization == .denied || library.authorization == .restricted) {
                Button("Not Now") { onFinish() }
                    .foregroundStyle(.tint)
                    .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private func primaryAction() {
        guard step == .access, !library.hasAccess else {
            advance()
            return
        }
        if library.authorization == .notDetermined {
            Task {
                await library.requestAccess()
                if library.hasAccess { advance() }
            }
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Pieces

/// A large symbol, a title and a line of text, centered.
private struct StepLayout: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 64))
                .foregroundStyle(.tint)
                .padding(.bottom, 8)
            Text(title)
                .font(.largeTitle.bold())
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }
}

/// One swipe direction and what it does.
private struct GestureRow: View {
    let symbol: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A placeholder photo card that swipes right, left and up in a loop.
private struct SwipeDemo: View {
    private enum Phase: CaseIterable {
        case center, right, centerAgain, left, centerOnce, up

        var offset: CGSize {
            switch self {
            case .right: CGSize(width: 70, height: 0)
            case .left: CGSize(width: -70, height: 0)
            case .up: CGSize(width: 0, height: -40)
            default: .zero
            }
        }

        var tilt: Double {
            switch self {
            case .right: 8
            case .left: -8
            default: 0
            }
        }

        var symbol: String? {
            switch self {
            case .right: "heart.fill"
            case .left: "trash.fill"
            case .up: "folder.fill"
            default: nil
            }
        }

        var color: Color {
            switch self {
            case .right: .green
            case .left: .red
            default: .blue
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            card(for: .center)
        } else {
            PhaseAnimator(Phase.allCases) { phase in
                card(for: phase)
            } animation: { phase in
                switch phase {
                case .center, .centerAgain, .centerOnce: .easeInOut(duration: 0.45).delay(0.35)
                default: .spring(response: 0.45, dampingFraction: 0.75).delay(0.25)
                }
            }
        }
    }

    private func card(for phase: Phase) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color(.secondarySystemBackground))
            .frame(width: 150, height: 200)
            .overlay {
                Image(systemName: "photo")
                    .font(.system(size: 44))
                    .foregroundStyle(.tertiary)
            }
            .overlay(alignment: .top) {
                if let symbol = phase.symbol {
                    Image(systemName: symbol)
                        .font(.title2)
                        .foregroundStyle(phase.color)
                        .padding(10)
                        .background(.regularMaterial, in: Circle())
                        .padding(.top, 14)
                        .transition(.opacity)
                }
            }
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
            .rotationEffect(.degrees(phase.tilt), anchor: .bottom)
            .offset(phase.offset)
            .accessibilityHidden(true)
    }
}
