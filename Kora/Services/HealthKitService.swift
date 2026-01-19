import Foundation
import HealthKit

/// Service for reading step count data from Apple Health
@MainActor
class HealthKitService: ObservableObject {
    private let healthStore = HKHealthStore()
    private let stepType = HKQuantityType(.stepCount)

    @Published var isAuthorized: Bool = false
    @Published var authorizationError: String?

    /// Check if HealthKit is available on this device
    var isHealthKitAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    /// Request authorization to read step count
    func requestAuthorization() async {
        guard isHealthKitAvailable else {
            authorizationError = "HealthKit is not available on this device"
            return
        }

        do {
            try await healthStore.requestAuthorization(
                toShare: [],
                read: [stepType]
            )
            // Check if we can read steps
            let status = healthStore.authorizationStatus(for: stepType)
            isAuthorized = status != .notDetermined
        } catch {
            authorizationError = error.localizedDescription
            isAuthorized = false
        }
    }

    /// Fetch total steps for today
    func fetchTodaySteps() async -> Int {
        guard isHealthKitAvailable else { return 0 }

        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: now,
            options: .strictStartDate
        )

        do {
            let steps = try await fetchStepCount(predicate: predicate)
            return steps
        } catch {
            print("Error fetching today's steps: \(error)")
            return 0
        }
    }

    /// Fetch total steps for yesterday
    func fetchYesterdaySteps() async -> Int {
        guard isHealthKitAvailable else { return 0 }

        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        guard let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) else {
            return 0
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfYesterday,
            end: startOfToday,
            options: .strictStartDate
        )

        do {
            let steps = try await fetchStepCount(predicate: predicate)
            return steps
        } catch {
            print("Error fetching yesterday's steps: \(error)")
            return 0
        }
    }

    /// Fetch daily steps for the past N days (for streak calculation)
    func fetchDailySteps(days: Int) async -> [Date: Int] {
        guard isHealthKitAvailable else { return [:] }

        let calendar = Calendar.current
        let now = Date()
        var dailySteps: [Date: Int] = [:]

        for dayOffset in 0..<days {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let startOfDay = calendar.startOfDay(for: date)
            guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { continue }

            let predicate = HKQuery.predicateForSamples(
                withStart: startOfDay,
                end: min(endOfDay, now),
                options: .strictStartDate
            )

            do {
                let steps = try await fetchStepCount(predicate: predicate)
                dailySteps[startOfDay] = steps
            } catch {
                dailySteps[startOfDay] = 0
            }
        }

        return dailySteps
    }

    /// Fetch total steps for the past 7 days
    func fetchWeekSteps() async -> Int {
        guard isHealthKitAvailable else { return 0 }

        let calendar = Calendar.current
        let now = Date()
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) else {
            return 0
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: weekAgo,
            end: now,
            options: .strictStartDate
        )

        do {
            let steps = try await fetchStepCount(predicate: predicate)
            return steps
        } catch {
            print("Error fetching week steps: \(error)")
            return 0
        }
    }

    /// Fetch all-time total steps (past 365 days as a reasonable limit)
    func fetchAllTimeSteps() async -> Int {
        guard isHealthKitAvailable else { return 0 }

        let calendar = Calendar.current
        let now = Date()
        guard let yearAgo = calendar.date(byAdding: .year, value: -1, to: now) else {
            return 0
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: yearAgo,
            end: now,
            options: .strictStartDate
        )

        do {
            let steps = try await fetchStepCount(predicate: predicate)
            return steps
        } catch {
            print("Error fetching all-time steps: \(error)")
            return 0
        }
    }

    // MARK: - Private Helpers

    private func fetchStepCount(predicate: NSPredicate) async throws -> Int {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                let steps = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                continuation.resume(returning: Int(steps))
            }

            healthStore.execute(query)
        }
    }
}
