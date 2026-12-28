import SwiftUI

/// The Pare Pro offer. It can always be closed: Pro is never needed to
/// review or delete photos already marked.
struct PaywallView: View {
    /// Called when the user closes the paywall or continues for free.
    let onClose: () -> Void
    /// Why the paywall opened, shown in place of the usual subtitle.
    var message: String? = nil

    @Environment(ProStore.self) private var pro
    @AppStorage(AppSettings.dailyGoalKey) private var dailyGoal = AppSettings.defaultDailyGoal
    @State private var selectedPlan: ProStore.Plan = .annual
    @State private var isWorking = false

    var body: some View {
        VStack(spacing: 0) {
            closeBar
            ScrollView {
                VStack(spacing: 24) {
                    header
                    features
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            footer
        }
        .background(Color(.systemBackground))
        .foregroundStyle(Color(.label))
        .tint(Color(.systemBlue))
    }

    // MARK: - Header

    private var closeBar: some View {
        HStack {
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(Color(.tertiarySystemFill), in: Circle())
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 8)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Color(.systemBlue), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            Text("Pare Pro")
                .font(.largeTitle.bold())
            Text(message ?? subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    /// Mentions the user's goal when it's above the free limit.
    private var subtitle: String {
        if dailyGoal > ProStore.freeDailyLimit {
            return "Reach your goal of \(dailyGoal) photos a day and get through your library faster."
        }
        return "Get through your library faster."
    }

    // MARK: - Features

    private var features: some View {
        VStack(alignment: .leading, spacing: 14) {
            FeatureRow(symbol: "infinity", title: "Unlimited daily sorting",
                       detail: "Free includes \(ProStore.freeDailyLimit) photos a day.")
            FeatureRow(symbol: "video", title: "Sort videos",
                       detail: "Swipe through your videos too, biggest first.")
            FeatureRow(symbol: "square.on.square", title: "Compare similar photos",
                       detail: "Bursts and near-duplicates side by side, as often as you like. "
                           + "Free includes \(ProStore.freeDailyCompares) a day.")
            FeatureRow(symbol: "camera.viewfinder", title: "Screenshots and blurry photos",
                       detail: "Sorted into their own piles to clear in one go.")
            FeatureRow(symbol: "internaldrive", title: "See space freed",
                       detail: "Sort by size and track how much storage you've cleared.")
        }
    }

    // MARK: - Plans

    private var plans: some View {
        VStack(spacing: 10) {
            ForEach(ProStore.Plan.allCases) { plan in
                PlanRow(plan: plan, isSelected: plan == selectedPlan) {
                    selectedPlan = plan
                }
            }
        }
    }

    // MARK: - Footer

    /// Pinned to the bottom so the plans and price are always visible.
    private var footer: some View {
        VStack(spacing: 6) {
            plans
                .padding(.bottom, 6)
            purchaseButton

            if !pro.canPurchase {
                Text("Purchases aren't available yet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button("Continue for Free", action: onClose)
                .font(.body)
                .foregroundStyle(.tint)
                .frame(minHeight: 44)

            legalLinks
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    @ViewBuilder
    private var purchaseButton: some View {
        if pro.canPurchase {
            Button {
                Task {
                    isWorking = true
                    await pro.purchase(selectedPlan)
                    isWorking = false
                    if pro.isPro { onClose() }
                }
            } label: {
                Group {
                    if isWorking {
                        ProgressView().tint(.white)
                    } else {
                        Text(selectedPlan.buttonTitle)
                    }
                }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(isWorking)
        } else {
            // Same shape as the real button, clearly greyed out.
            Text(selectedPlan.buttonTitle)
                .font(.headline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Color(.tertiarySystemFill), in: Capsule())
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Purchases aren't available yet")
        }
    }

    private var legalLinks: some View {
        HStack(spacing: 16) {
            Button("Restore Purchases") {
                Task { await pro.restore() }
            }
            .disabled(!pro.canPurchase)
            if let terms = ProStore.termsURL {
                Link("Terms", destination: terms)
            }
            if let privacy = ProStore.privacyURL {
                Link("Privacy", destination: privacy)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

// MARK: - Pieces

private struct FeatureRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A selectable plan, with the price and a short explanation.
private struct PlanRow: View {
    let plan: ProStore.Plan
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(plan.title).font(.headline)
                        if let badge = plan.badge {
                            Text(badge)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color(.systemBlue), in: Capsule())
                        }
                    }
                    Text(plan.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(plan.placeholderPrice)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? Color(.systemBlue) : .clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
