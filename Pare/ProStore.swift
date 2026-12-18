import SwiftUI

/// Pare Pro: the plans on offer and whether the user has bought one.
///
/// Purchases are switched off until the App Store products exist. While
/// they're off, the paywall can be shown but nothing can be bought, and
/// no limits are enforced.
///
/// Before switching purchases on:
/// 1. Create the products in App Store Connect, using the IDs in `Plan`.
/// 2. Load them with StoreKit 2 (`Product.products(for:)`) and show their
///    `displayPrice` instead of `placeholderPrice`.
/// 3. Implement `purchase(_:)` and `restore()`, and keep `isPro` in step
///    with `Transaction.currentEntitlements`.
/// 4. Set `termsURL` and `privacyURL`; Apple requires both for subscriptions.
/// 5. Only list features in the paywall that the app actually has.
@MainActor
@Observable
final class ProStore {
    /// Turn on once the paid developer account and products are set up.
    static let purchasesEnabled = false

    /// How many photos a free user may sort each day, once limits are on.
    static let freeDailyLimit = 50

    static let termsURL: URL? = nil
    static let privacyURL: URL? = nil

    enum Plan: String, CaseIterable, Identifiable {
        case annual = "com.placeholder.pare.pro.annual"
        case lifetime = "com.placeholder.pare.pro.lifetime"

        var id: String { rawValue }

        var title: String {
            switch self {
            case .annual: "Yearly"
            case .lifetime: "Lifetime"
            }
        }

        /// Planned price, shown until real App Store prices are loaded.
        var placeholderPrice: String {
            switch self {
            case .annual: "$24.99 a year"
            case .lifetime: "$39.99 once"
            }
        }

        var detail: String {
            switch self {
            case .annual: "7-day free trial"
            case .lifetime: "One-time purchase"
            }
        }

        var badge: String? { self == .annual ? "Best Value" : nil }

        var buttonTitle: String {
            switch self {
            case .annual: "Start Free Trial"
            case .lifetime: "Buy Lifetime"
            }
        }
    }

    private(set) var isPro = false

    var canPurchase: Bool { Self.purchasesEnabled }

    func purchase(_ plan: Plan) async {
        guard Self.purchasesEnabled else { return }
        // Purchasing with StoreKit 2 goes here.
    }

    func restore() async {
        guard Self.purchasesEnabled else { return }
        // Restoring with StoreKit 2 (`AppStore.sync()`) goes here.
    }
}
