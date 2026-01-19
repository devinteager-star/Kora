import Foundation
import SwiftUI

/// Represents a celebration event to show the user
struct CelebrationEvent: Equatable {
    enum CelebrationType {
        case stepsGained(Int)
        case milestoneReached(Milestone)
        case dailyGoal(Int)
        case streakMilestone(Int)
    }

    let type: CelebrationType
    let timestamp: Date

    static func == (lhs: CelebrationEvent, rhs: CelebrationEvent) -> Bool {
        lhs.timestamp == rhs.timestamp
    }

    var title: String {
        switch type {
        case .stepsGained(let steps):
            if steps >= 5000 {
                return "Amazing walk!"
            } else if steps >= 2000 {
                return "Great walk!"
            } else if steps >= 500 {
                return "Nice walk!"
            } else {
                return "Your meadow grew!"
            }
        case .milestoneReached(let milestone):
            return milestone.name
        case .dailyGoal:
            return "Goal reached!"
        case .streakMilestone(let days):
            return "\(days) day streak!"
        }
    }

    var message: String {
        switch type {
        case .stepsGained(let steps):
            let formatted = formatSteps(steps)
            if steps >= 5000 {
                return "+\(formatted) steps · Your meadow is flourishing"
            } else if steps >= 2000 {
                return "+\(formatted) steps · New life is blooming"
            } else if steps >= 500 {
                return "+\(formatted) steps · Every step counts"
            } else {
                return "+\(formatted) steps since last visit"
            }
        case .milestoneReached(let milestone):
            return milestone.description
        case .dailyGoal(let steps):
            return "\(formatSteps(steps)) steps today!"
        case .streakMilestone:
            return "Keep up the momentum!"
        }
    }

    var icon: String {
        switch type {
        case .stepsGained(let steps):
            if steps >= 5000 { return "sparkles" }
            else if steps >= 2000 { return "leaf.fill" }
            else { return "leaf" }
        case .milestoneReached:
            return "star.fill"
        case .dailyGoal:
            return "checkmark.circle.fill"
        case .streakMilestone:
            return "flame.fill"
        }
    }

    private func formatSteps(_ steps: Int) -> String {
        if steps >= 1000 {
            let thousands = Double(steps) / 1000.0
            if thousands >= 10 {
                return String(format: "%.0fK", thousands)
            }
            return String(format: "%.1fK", thousands)
        }
        return "\(steps)"
    }
}

/// ViewModel that connects HealthKit steps to the meadow world state
@MainActor
class MeadowViewModel: ObservableObject {
    @Published var worldState: WorldState
    @Published var isLoading: Bool = true
    @Published var hasRequestedPermission: Bool = false

    // Celebration tracking
    @Published var currentCelebration: CelebrationEvent?
    @Published var showCelebration: Bool = false

    // Milestone journey sheet
    @Published var showMilestoneJourney: Bool = false

    private let healthKitService: HealthKitService

    // Keys for UserDefaults
    private let lastKnownStepsKey = "lastKnownTotalSteps"
    private let lastKnownMilestoneKey = "lastKnownMilestoneId"
    private let lastKnownStreakKey = "lastKnownStreak"
    private let bestStreakKey = "bestStreak"
    private let dailyGoalKey = "dailyGoal"
    private let lastGoalHitDateKey = "lastGoalHitDate"

    init() {
        self.healthKitService = HealthKitService()
        self.worldState = WorldState(totalSteps: 0)
        self.hasRequestedPermission = UserDefaults.standard.bool(forKey: "hasRequestedHealthKitPermission")
    }

    /// Request HealthKit authorization and fetch initial steps
    func requestAuthorizationAndFetchSteps() async {
        await healthKitService.requestAuthorization()

        UserDefaults.standard.set(true, forKey: "hasRequestedHealthKitPermission")
        hasRequestedPermission = true

        await refreshSteps()
    }

    /// Refresh step count from HealthKit
    func refreshSteps() async {
        isLoading = true

        // Fetch all stats in parallel
        async let allTimeSteps = healthKitService.fetchAllTimeSteps()
        async let todaySteps = healthKitService.fetchTodaySteps()
        async let yesterdaySteps = healthKitService.fetchYesterdaySteps()
        async let dailyStepsData = healthKitService.fetchDailySteps(days: 30)

        let (total, today, yesterday, dailyHistory) = await (allTimeSteps, todaySteps, yesterdaySteps, dailyStepsData)

        // Calculate streak
        let streak = calculateStreak(from: dailyHistory, todaySteps: today)
        let bestStreak = max(streak, UserDefaults.standard.integer(forKey: bestStreakKey))
        UserDefaults.standard.set(bestStreak, forKey: bestStreakKey)

        // Get daily goal
        let dailyGoal = UserDefaults.standard.integer(forKey: dailyGoalKey)
        let finalGoal = dailyGoal > 0 ? dailyGoal : 10_000

        // Build stats
        let stats = UserStats(
            todaySteps: today,
            yesterdaySteps: yesterday,
            totalSteps: total,
            dailyGoal: finalGoal,
            currentStreak: streak,
            bestStreak: bestStreak,
            lastUpdated: Date()
        )

        let newWorldState = WorldState(stats: stats, lastUpdated: Date())

        // Check for celebrations
        await checkForCelebrations(
            newStats: stats,
            newWorldState: newWorldState
        )

        worldState = newWorldState
        isLoading = false

        // Save current state
        UserDefaults.standard.set(total, forKey: lastKnownStepsKey)
        UserDefaults.standard.set(newWorldState.currentMilestone.id, forKey: lastKnownMilestoneKey)
    }

    /// Calculate walking streak
    private func calculateStreak(from dailySteps: [Date: Int], todaySteps: Int) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dailyGoal = UserDefaults.standard.integer(forKey: dailyGoalKey)
        let goal = dailyGoal > 0 ? dailyGoal : 10_000

        var streak = 0

        // Check if today counts (at least some steps toward goal)
        let todayProgress = Double(todaySteps) / Double(goal)
        var checkDate = today

        // If today isn't complete yet but has good progress, start from today
        // Otherwise start from yesterday
        if todayProgress >= 1.0 {
            streak = 1
            checkDate = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        } else {
            checkDate = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        }

        // Count consecutive days that hit the goal
        for _ in 0..<30 {
            let dateKey = calendar.startOfDay(for: checkDate)
            if let steps = dailySteps[dateKey], steps >= goal {
                streak += 1
                checkDate = calendar.date(byAdding: .day, value: -1, to: checkDate) ?? checkDate
            } else {
                break
            }
        }

        return streak
    }

    /// Check if we should show a celebration
    private func checkForCelebrations(newStats: UserStats, newWorldState: WorldState) async {
        let lastKnownSteps = UserDefaults.standard.integer(forKey: lastKnownStepsKey)
        let lastKnownMilestoneId = UserDefaults.standard.integer(forKey: lastKnownMilestoneKey)

        // Priority 1: New milestone reached
        if newWorldState.currentMilestone.id > lastKnownMilestoneId && lastKnownMilestoneId > 0 {
            triggerCelebration(.milestoneReached(newWorldState.currentMilestone))
            return
        }

        // Priority 2: Daily goal hit (check if not already celebrated today)
        let lastGoalHitDate = UserDefaults.standard.object(forKey: lastGoalHitDateKey) as? Date
        let today = Calendar.current.startOfDay(for: Date())
        let alreadyCelebratedGoalToday = lastGoalHitDate.map { Calendar.current.isDate($0, inSameDayAs: today) } ?? false

        if newStats.hitDailyGoal && !alreadyCelebratedGoalToday {
            UserDefaults.standard.set(Date(), forKey: lastGoalHitDateKey)
            triggerCelebration(.dailyGoal(newStats.todaySteps))
            return
        }

        // Priority 3: Significant steps gained since last check
        let stepsGained = newStats.totalSteps - lastKnownSteps
        if stepsGained >= 200 && lastKnownSteps > 0 {
            triggerCelebration(.stepsGained(stepsGained))
            return
        }
    }

    /// Trigger a celebration event
    private func triggerCelebration(_ type: CelebrationEvent.CelebrationType) {
        currentCelebration = CelebrationEvent(type: type, timestamp: Date())

        Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                showCelebration = true
            }

            try? await Task.sleep(nanoseconds: 4_000_000_000)
            dismissCelebration()
        }
    }

    /// Dismiss the current celebration
    func dismissCelebration() {
        withAnimation(.easeOut(duration: 0.3)) {
            showCelebration = false
        }

        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            currentCelebration = nil
        }
    }

    /// Update daily goal
    func setDailyGoal(_ goal: Int) {
        UserDefaults.standard.set(goal, forKey: dailyGoalKey)
        Task {
            await refreshSteps()
        }
    }

    /// Check if HealthKit is available
    var isHealthKitAvailable: Bool {
        healthKitService.isHealthKitAvailable
    }

    /// Get authorization error if any
    var authorizationError: String? {
        healthKitService.authorizationError
    }

    /// Check if authorized to read steps
    var isAuthorized: Bool {
        healthKitService.isAuthorized
    }
}
