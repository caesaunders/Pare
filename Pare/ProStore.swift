import SwiftUI

/// Pare Pro: the plans on offer and whether the user has bought one.
///
/// Purchases are switched off until the App Store products exist. While
/// they're off, the paywall can be shown but nothing can be bought, and
/// limits apply only in debug builds, so they can be tried out.
///
/// Before switching purchases on:
/// 1. Create the products in App Store Connect, using the IDs in `Plan`.
/// 2. Load them with StoreKit 2 (`Product.products(for:)`) and show their
///    `displayPrice` instead of `placeholderPrice`.
/// 3. Implement `purchase(_:)` and `restore()`, and keep `hasPurchased` in step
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

    /// How many groups of similar photos a free user may compare each day.
    static let freeDailyCompares = 5

    /// Whether free limits apply. Always in debug builds, so they can be
    /// tried out; in release builds, only once Pro can be bought.
    static var limitsEnforced: Bool {
        #if DEBUG
        true
        #else
        purchasesEnabled
        #endif
    }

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

    /// Whether the user has bought Pare Pro.
    private(set) var hasPurchased = false

    var isPro: Bool {
        #if DEBUG
        hasPurchased || debugPro
        #else
        hasPurchased
        #endif
    }

    #if DEBUG
    /// Debug builds only: turns Pro features on without buying, to try them.
    var debugPro = UserDefaults.standard.bool(forKey: "debugPro") {
        didSet { UserDefaults.standard.set(debugPro, forKey: "debugPro") }
    }
    #endif

    // MARK: - Comparing similar photos

    private static let compareDayKey = "compareDay"
    private static let compareCountKey = "compareCount"

    /// The day the comparisons below were counted on, and how many.
    private var compareDay = UserDefaults.standard.string(forKey: ProStore.compareDayKey)
    private var compareCount = UserDefaults.standard.integer(forKey: ProStore.compareCountKey)

    private static func today() -> String {
        // The local date, so the count resets at the user's midnight.
        let day = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return "\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }

    /// Comparisons left today, or nil when there's no limit.
    var comparesLeftToday: Int? {
        guard Self.limitsEnforced, !isPro else { return nil }
        let used = compareDay == Self.today() ? compareCount : 0
        return max(Self.freeDailyCompares - used, 0)
    }

    var canCompare: Bool { comparesLeftToday.map { $0 > 0 } ?? true }

    /// Counts a finished comparison toward today's free limit.
    func recordCompare() {
        let today = Self.today()
        if compareDay != today {
            compareDay = today
            compareCount = 0
        }
        compareCount += 1
        UserDefaults.standard.set(compareDay, forKey: Self.compareDayKey)
        UserDefaults.standard.set(compareCount, forKey: Self.compareCountKey)
    }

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
