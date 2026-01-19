import Foundation
import SwiftUI

/// Manages trial period and subscription state
@MainActor
class SubscriptionService: ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var subscriptionState: SubscriptionState = .unknown
    @Published var storeKitService: StoreKitService

    // MARK: - Private Properties

    private let trialDurationDays: Int = 3
    private let installDateKey = "appInstallDate"

    // MARK: - Computed Properties

    var isTrialActive: Bool {
        guard case .trial(let daysRemaining) = subscriptionState else { return false }
        return daysRemaining > 0
    }

    var isSubscribed: Bool {
        if case .subscribed = subscriptionState { return true }
        return false
    }

    var hasFullAccess: Bool {
        isTrialActive || isSubscribed
    }

    var trialDaysRemaining: Int {
        guard case .trial(let days) = subscriptionState else { return 0 }
        return days
    }

    // MARK: - Initialization

    init() {
        self.storeKitService = StoreKitService()
        checkSubscriptionState()
    }

    // MARK: - Public Methods

    /// Check and update the current subscription state
    func checkSubscriptionState() {
        // Check if user has active subscription via StoreKit
        if storeKitService.hasActiveSubscription {
            subscriptionState = .subscribed
            return
        }

        // Check trial status
        let installDate = getOrCreateInstallDate()
        let daysSinceInstall = Calendar.current.dateComponents(
            [.day],
            from: installDate,
            to: Date()
        ).day ?? 0

        let daysRemaining = max(0, trialDurationDays - daysSinceInstall)

        if daysRemaining > 0 {
            subscriptionState = .trial(daysRemaining: daysRemaining)
        } else {
            subscriptionState = .expired
        }
    }

    /// Mark user as subscribed (called after successful purchase)
    func activateSubscription() {
        subscriptionState = .subscribed
    }

    /// Refresh subscription state from StoreKit
    func refreshSubscriptionState() async {
        await storeKitService.refreshPurchasedProducts()
        checkSubscriptionState()
    }

    // MARK: - Private Methods

    private func getOrCreateInstallDate() -> Date {
        if let savedDate = UserDefaults.standard.object(forKey: installDateKey) as? Date {
            return savedDate
        }

        let now = Date()
        UserDefaults.standard.set(now, forKey: installDateKey)
        return now
    }
}

// MARK: - Subscription State

enum SubscriptionState: Equatable {
    case unknown
    case trial(daysRemaining: Int)
    case subscribed
    case expired

    var displayText: String {
        switch self {
        case .unknown:
            return ""
        case .trial(let days):
            if days == 1 {
                return "1 day left in trial"
            }
            return "\(days) days left in trial"
        case .subscribed:
            return "Premium"
        case .expired:
            return "Trial ended"
        }
    }
}
