import SwiftUI

/// A list of daily goal choices, with a custom amount. Used in onboarding
/// and from the home page.
struct GoalPicker: View {
    @Binding var goal: Int

    private var isCustom: Bool { !AppSettings.goalPresets.contains(goal) }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(AppSettings.goalPresets, id: \.self) { preset in
                Button {
                    goal = preset
                } label: {
                    row(title: "\(preset) photos",
                        detail: "About \(AppSettings.minutes(forPhotos: preset)) min a day",
                        isSelected: goal == preset)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(goal == preset ? .isSelected : [])
                Divider().padding(.leading, 16)
            }
            customRow
        }
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func row(title: String, detail: String, isSelected: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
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
                Text(isCustom ? "\(goal) photos" : "Custom")
                    .font(.body)
                    .monospacedDigit()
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
