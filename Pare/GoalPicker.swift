import SwiftUI

/// A list of daily goal choices, with a custom amount. Used in onboarding
/// and from the home page. Goals above the free daily limit are marked Pro.
struct GoalPicker: View {
    @Binding var goal: Int

    @Environment(ProStore.self) private var pro

    private var isCustom: Bool { !AppSettings.goalPresets.contains(goal) }

    /// Whether a goal is more than free users can sort in a day.
    private func needsPro(_ value: Int) -> Bool {
        !pro.isPro && value > ProStore.freeDailyLimit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 0) {
                ForEach(AppSettings.goalPresets, id: \.self) { preset in
                    Button {
                        goal = preset
                    } label: {
                        row(title: "\(preset) photos",
                            detail: "About \(AppSettings.minutes(forPhotos: preset)) min a day",
                            isSelected: goal == preset,
                            showsProBadge: needsPro(preset))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(goal == preset ? .isSelected : [])
                    Divider().padding(.leading, 16)
                }
                customRow
            }
            .background(Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            // Space for the note is always reserved, so the content above
            // doesn't move when the note appears or disappears.
            if !pro.isPro {
                ZStack(alignment: .topLeading) {
                    // Sized for the longest goal, so the height never changes.
                    proNote(for: AppSettings.goalRange.upperBound)
                        .hidden()
                    proNote(for: goal)
                        .opacity(needsPro(goal) ? 1 : 0)
                        .accessibilityHidden(!needsPro(goal))
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: needsPro(goal))
    }

    private func proNote(for value: Int) -> some View {
        Label {
            Text("Free includes \(ProStore.freeDailyLimit) photos a day. A goal of \(value) needs Pare Pro.")
        } icon: {
            Image(systemName: "sparkles")
                .foregroundStyle(.tint)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)  // wrap instead of truncating
        .padding(.horizontal, 4)
    }

    /// A small label marking a goal that needs Pare Pro.
    private var proBadge: some View {
        Text("PRO")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(.systemBlue).opacity(0.14), in: Capsule())
            .accessibilityLabel("Needs Pare Pro")
    }

    private func row(title: String, detail: String, isSelected: Bool, showsProBadge: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(.primary)
                    if showsProBadge { proBadge }
                }
                // The time estimate shows only for the chosen goal.
                if isSelected {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.2), value: isSelected)
    }

    private var customRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(isCustom ? "\(goal) photos" : "Custom")
                        .font(.body)
                        .monospacedDigit()
                    if isCustom && needsPro(goal) { proBadge }
                }
                Text(isCustom ? "About \(AppSettings.minutes(forPhotos: goal)) min a day" : "Choose your own amount")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Stepper("Custom goal", value: $goal, in: AppSettings.goalRange, step: AppSettings.goalStep)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(goal) photos a day")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: goal = min(goal + AppSettings.goalStep, AppSettings.goalRange.upperBound)
            case .decrement: goal = max(goal - AppSettings.goalStep, AppSettings.goalRange.lowerBound)
            @unknown default: break
            }
        }
    }
}
