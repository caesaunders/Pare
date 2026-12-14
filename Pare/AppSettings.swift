import Foundation

/// Saved preferences and the constants they use.
enum AppSettings {
    /// Whether the user has finished onboarding.
    static let onboardingKey = "hasCompletedOnboarding"

    /// How many photos the user wants to sort each day.
    static let dailyGoalKey = "dailyGoal"
    static let defaultDailyGoal = 50
    static let goalPresets = [25, 50, 100, 200]
    static let goalRange = 5...1000
    static let goalStep = 5

    /// Roughly how long sorting takes, for "about 2 min a day" estimates.
    static let secondsPerPhoto = 2.0

    static func minutes(forPhotos count: Int) -> Int {
        max(1, Int((Double(count) * secondsPerPhoto / 60).rounded()))
    }

    /// Days needed to sort `remaining` photos at `goal` a day.
    static func days(toSort remaining: Int, atGoal goal: Int) -> Int {
        guard remaining > 0, goal > 0 else { return 0 }
        return Int((Double(remaining) / Double(goal)).rounded(.up))
    }
}
