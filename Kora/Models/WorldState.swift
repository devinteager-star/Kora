import Foundation
import SwiftUI

// MARK: - Milestone System

/// Individual milestones that unlock visual elements
struct Milestone: Identifiable, Equatable {
    let id: Int
    let steps: Int
    let name: String
    let description: String
    let unlocks: [UnlockableElement]

    static let all: [Milestone] = [
        Milestone(id: 0, steps: 0, name: "Fresh Start", description: "Your journey begins", unlocks: [.basicGround]),
        Milestone(id: 1, steps: 500, name: "First Steps", description: "The earth awakens", unlocks: [.grassPatches]),
        Milestone(id: 2, steps: 1_000, name: "Sprouting", description: "Life emerges", unlocks: [.tallGrass, .wildflowers]),
        Milestone(id: 3, steps: 2_500, name: "Early Bloom", description: "Colors appear", unlocks: [.butterflies, .moreFlowers]),
        Milestone(id: 4, steps: 5_000, name: "Growing", description: "The meadow takes shape", unlocks: [.smallTrees, .birds]),
        Milestone(id: 5, steps: 10_000, name: "Thriving", description: "Nature flourishes", unlocks: [.tallTrees, .distantHills]),
        Milestone(id: 6, steps: 15_000, name: "Garden", description: "A garden takes root", unlocks: [.tulips]),
        Milestone(id: 7, steps: 25_000, name: "Flourishing", description: "A vibrant ecosystem", unlocks: [.mountains, .pollen, .daisies]),
        Milestone(id: 8, steps: 50_000, name: "Companion", description: "A loyal friend appears", unlocks: [.companionDog]),
        Milestone(id: 9, steps: 75_000, name: "Oasis", description: "A serene pond appears", unlocks: [.pond, .sunflowers]),
        Milestone(id: 10, steps: 100_000, name: "Sanctuary", description: "A place to rest", unlocks: [.campfire, .bench]),
        Milestone(id: 11, steps: 250_000, name: "Haven", description: "Life flourishes around you", unlocks: [.butterflySwarm, .birdFlock]),
        Milestone(id: 12, steps: 500_000, name: "Homestead", description: "Your meadow becomes home", unlocks: [.cabin]),
        Milestone(id: 13, steps: 1_000_000, name: "Legendary", description: "A world of wonder", unlocks: [.shootingStar, .rainbow, .auroraEffects]),
    ]

    /// Get all milestones up to and including current
    static func achieved(for steps: Int) -> [Milestone] {
        all.filter { $0.steps <= steps }
    }

    static func current(for steps: Int) -> Milestone {
        for milestone in all.reversed() {
            if steps >= milestone.steps {
                return milestone
            }
        }
        return all[0]
    }

    static func next(for steps: Int) -> Milestone? {
        for milestone in all {
            if steps < milestone.steps {
                return milestone
            }
        }
        return nil
    }

    static func progress(for steps: Int) -> Double {
        let current = current(for: steps)
        guard let next = next(for: steps) else { return 1.0 }

        let stepsIntoMilestone = steps - current.steps
        let stepsNeeded = next.steps - current.steps

        return min(1.0, max(0.0, Double(stepsIntoMilestone) / Double(stepsNeeded)))
    }

    /// Icon for milestone
    var icon: String {
        switch id {
        case 0: return "leaf"
        case 1: return "leaf.fill"
        case 2: return "camera.macro"
        case 3: return "ladybug.fill"
        case 4: return "tree.fill"
        case 5: return "mountain.2.fill"
        case 6: return "camera.macro"      // Garden (tulips)
        case 7: return "sparkles"          // Flourishing
        case 8: return "dog.fill"          // Companion
        case 9: return "drop.fill"         // Oasis (pond)
        case 10: return "flame.fill"       // Sanctuary (campfire)
        case 11: return "bird.fill"        // Haven (wildlife)
        case 12: return "house.fill"       // Homestead (cabin)
        case 13: return "star.fill"        // Legendary
        default: return "leaf"
        }
    }

    /// Whether this is a major milestone with special rewards
    var isMajor: Bool {
        steps >= 50_000
    }

    /// Formatted step requirement
    var formattedSteps: String {
        if steps >= 1000 {
            return "\(steps / 1000)K"
        }
        return "\(steps)"
    }
}

/// Elements that can be unlocked
enum UnlockableElement: String, CaseIterable {
    // Basic elements (0-25K)
    case basicGround
    case grassPatches
    case tallGrass
    case wildflowers
    case moreFlowers
    case butterflies
    case birds
    case smallTrees
    case tallTrees
    case distantHills
    case mountains
    case pollen

    // Major rewards (50K+)
    case companionDog      // 50K - Animated dog companion
    case pond              // 75K - Serene pond with lily pads
    case campfire          // 100K - Cozy campfire
    case bench             // 100K - Resting spot
    case butterflySwarm    // 250K - Group of butterflies
    case birdFlock         // 250K - Flock of birds
    case cabin             // 500K - Small cabin/structure
    case shootingStar      // 1M - Occasional shooting star
    case rainbow           // 1M - Rainbow effect
    case auroraEffects     // 1M - Northern lights
    case snowPeaks         // Kept for compatibility

    // Flower varieties
    case tulips            // 15K - Tulip flowers
    case daisies           // 30K - Daisy flowers
    case sunflowers        // 75K - Tall sunflowers

    /// User-friendly display name
    var displayName: String {
        switch self {
        case .basicGround: return "Earth"
        case .grassPatches: return "Grass"
        case .tallGrass: return "Tall Grass"
        case .wildflowers: return "Wildflowers"
        case .moreFlowers: return "Flower Clusters"
        case .butterflies: return "Butterflies"
        case .birds: return "Birds"
        case .smallTrees: return "Young Trees"
        case .tallTrees: return "Tall Trees"
        case .distantHills: return "Rolling Hills"
        case .mountains: return "Mountains"
        case .snowPeaks: return "Snow Peaks"
        case .pollen: return "Floating Pollen"
        case .companionDog: return "Companion"
        case .pond: return "Pond"
        case .campfire: return "Campfire"
        case .bench: return "Bench"
        case .butterflySwarm: return "Butterfly Garden"
        case .birdFlock: return "Bird Sanctuary"
        case .cabin: return "Cabin"
        case .shootingStar: return "Shooting Stars"
        case .rainbow: return "Rainbow"
        case .auroraEffects: return "Aurora"
        case .tulips: return "Tulips"
        case .daisies: return "Daisies"
        case .sunflowers: return "Sunflowers"
        }
    }

    /// Icon for the element
    var icon: String {
        switch self {
        case .basicGround: return "square.fill"
        case .grassPatches, .tallGrass: return "leaf.fill"
        case .wildflowers, .moreFlowers: return "camera.macro"
        case .butterflies, .butterflySwarm: return "ladybug.fill"
        case .birds, .birdFlock: return "bird.fill"
        case .smallTrees, .tallTrees: return "tree.fill"
        case .distantHills: return "mountain.2"
        case .mountains: return "mountain.2.fill"
        case .snowPeaks: return "snowflake"
        case .pollen: return "sparkle"
        case .companionDog: return "dog.fill"
        case .pond: return "drop.fill"
        case .campfire: return "flame.fill"
        case .bench: return "chair.lounge.fill"
        case .cabin: return "house.fill"
        case .shootingStar: return "star.fill"
        case .rainbow: return "rainbow"
        case .auroraEffects: return "sparkles"
        case .tulips, .daisies, .sunflowers: return "camera.macro"
        }
    }

    /// Whether this is a major reward (special celebration)
    var isMajorReward: Bool {
        switch self {
        case .companionDog, .pond, .campfire, .cabin, .shootingStar, .rainbow, .auroraEffects:
            return true
        default:
            return false
        }
    }
}

// MARK: - Time of Day

enum TimeOfDay: String {
    case dawn
    case morning
    case midday
    case afternoon
    case sunset
    case dusk
    case night

    static var current: TimeOfDay {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<7: return .dawn
        case 7..<10: return .morning
        case 10..<14: return .midday
        case 14..<17: return .afternoon
        case 17..<19: return .sunset
        case 19..<21: return .dusk
        default: return .night
        }
    }

    var displayName: String {
        switch self {
        case .dawn: return "Dawn"
        case .morning: return "Morning"
        case .midday: return "Midday"
        case .afternoon: return "Afternoon"
        case .sunset: return "Sunset"
        case .dusk: return "Dusk"
        case .night: return "Night"
        }
    }

    var skyColors: [Color] {
        switch self {
        case .dawn:
            return [
                Color(red: 0.95, green: 0.75, blue: 0.80),
                Color(red: 0.98, green: 0.85, blue: 0.75),
                Color(red: 0.70, green: 0.85, blue: 0.95)
            ]
        case .morning:
            return [
                Color(red: 0.53, green: 0.81, blue: 0.98),
                Color(red: 0.70, green: 0.90, blue: 0.98),
                Color(red: 0.94, green: 0.96, blue: 0.90)
            ]
        case .midday:
            return [
                Color(red: 0.45, green: 0.75, blue: 0.98),
                Color(red: 0.60, green: 0.85, blue: 0.98),
                Color(red: 0.85, green: 0.95, blue: 0.98)
            ]
        case .afternoon:
            return [
                Color(red: 0.50, green: 0.78, blue: 0.95),
                Color(red: 0.75, green: 0.88, blue: 0.95),
                Color(red: 0.92, green: 0.94, blue: 0.88)
            ]
        case .sunset:
            return [
                Color(red: 0.98, green: 0.65, blue: 0.50),
                Color(red: 0.98, green: 0.80, blue: 0.60),
                Color(red: 0.95, green: 0.90, blue: 0.75)
            ]
        case .dusk:
            return [
                Color(red: 0.40, green: 0.35, blue: 0.60),
                Color(red: 0.70, green: 0.50, blue: 0.65),
                Color(red: 0.90, green: 0.70, blue: 0.70)
            ]
        case .night:
            return [
                Color(red: 0.10, green: 0.12, blue: 0.25),
                Color(red: 0.15, green: 0.18, blue: 0.35),
                Color(red: 0.25, green: 0.28, blue: 0.45)
            ]
        }
    }

    var sunPosition: CGFloat {
        switch self {
        case .dawn: return 0.85
        case .morning: return 0.25
        case .midday: return 0.12
        case .afternoon: return 0.20
        case .sunset: return 0.75
        case .dusk: return 0.95
        case .night: return 1.2
        }
    }

    var sunColor: Color {
        switch self {
        case .dawn, .sunset: return Color(red: 1.0, green: 0.85, blue: 0.60)
        case .morning, .afternoon: return Color(red: 1.0, green: 0.98, blue: 0.85)
        case .midday: return Color(red: 1.0, green: 1.0, blue: 0.95)
        case .dusk: return Color(red: 1.0, green: 0.70, blue: 0.55)
        case .night: return Color(red: 0.90, green: 0.92, blue: 1.0)
        }
    }

    var ambientLight: Double {
        switch self {
        case .dawn: return 0.6
        case .morning: return 0.85
        case .midday: return 1.0
        case .afternoon: return 0.9
        case .sunset: return 0.7
        case .dusk: return 0.4
        case .night: return 0.2
        }
    }

    /// Fog/mist color for atmospheric depth
    var fogColor: Color {
        switch self {
        case .dawn:
            return Color(red: 0.95, green: 0.88, blue: 0.90)
        case .morning:
            return Color(red: 0.85, green: 0.92, blue: 0.98)
        case .midday:
            return Color(red: 0.90, green: 0.95, blue: 1.0)
        case .afternoon:
            return Color(red: 0.92, green: 0.95, blue: 0.98)
        case .sunset:
            return Color(red: 1.0, green: 0.90, blue: 0.80)
        case .dusk:
            return Color(red: 0.60, green: 0.55, blue: 0.70)
        case .night:
            return Color(red: 0.20, green: 0.22, blue: 0.35)
        }
    }
}

// MARK: - User Stats

/// Comprehensive user statistics
struct UserStats {
    var todaySteps: Int = 0
    var yesterdaySteps: Int = 0
    var totalSteps: Int = 0
    var dailyGoal: Int = 10_000
    var currentStreak: Int = 0
    var bestStreak: Int = 0
    var lastUpdated: Date = Date()

    /// Progress toward daily goal (0.0 to 1.0+)
    var dailyProgress: Double {
        guard dailyGoal > 0 else { return 0 }
        return Double(todaySteps) / Double(dailyGoal)
    }

    /// Steps remaining to hit daily goal
    var stepsToGoal: Int {
        max(0, dailyGoal - todaySteps)
    }

    /// Did user hit their goal today?
    var hitDailyGoal: Bool {
        todaySteps >= dailyGoal
    }

    /// Comparison to yesterday
    var vsYesterday: Int {
        todaySteps - yesterdaySteps
    }

    /// Formatted comparison string
    var vsYesterdayText: String {
        let diff = vsYesterday
        if diff > 0 {
            return "+\(formatSteps(diff)) vs yesterday"
        } else if diff < 0 {
            return "\(formatSteps(diff)) vs yesterday"
        } else {
            return "Same as yesterday"
        }
    }

    private func formatSteps(_ steps: Int) -> String {
        let absSteps = abs(steps)
        if absSteps >= 1000 {
            let thousands = Double(absSteps) / 1000.0
            if thousands >= 10 {
                return String(format: "%.0fK", thousands)
            }
            return String(format: "%.1fK", thousands)
        }
        return "\(steps)"
    }
}

// MARK: - World State

/// Holds the current state of the user's world
struct WorldState {
    var stats: UserStats
    var lastUpdated: Date

    // Convenience accessors
    var totalSteps: Int { stats.totalSteps }
    var todaySteps: Int { stats.todaySteps }

    // Computed properties
    var currentMilestone: Milestone {
        Milestone.current(for: totalSteps)
    }

    var nextMilestone: Milestone? {
        Milestone.next(for: totalSteps)
    }

    var achievedMilestones: [Milestone] {
        Milestone.achieved(for: totalSteps)
    }

    var progressToNextMilestone: Double {
        Milestone.progress(for: totalSteps)
    }

    var stepsToNextMilestone: Int {
        guard let next = nextMilestone else { return 0 }
        return next.steps - totalSteps
    }

    var timeOfDay: TimeOfDay {
        TimeOfDay.current
    }

    /// Check if an element is unlocked
    func isUnlocked(_ element: UnlockableElement) -> Bool {
        for milestone in Milestone.all {
            if milestone.steps <= totalSteps && milestone.unlocks.contains(element) {
                return true
            }
        }
        return false
    }

    /// Get all unlocked elements
    var unlockedElements: [UnlockableElement] {
        var elements: [UnlockableElement] = []
        for milestone in Milestone.all where milestone.steps <= totalSteps {
            elements.append(contentsOf: milestone.unlocks)
        }
        return elements
    }

    /// Get unlock progress for an element (0 if locked, 1 if fully unlocked, or partial)
    func unlockProgress(for element: UnlockableElement) -> Double {
        guard let milestone = Milestone.all.first(where: { $0.unlocks.contains(element) }) else {
            return 0
        }

        if totalSteps >= milestone.steps {
            return 1.0
        }

        let previousMilestoneSteps = Milestone.all
            .filter { $0.steps < milestone.steps }
            .map { $0.steps }
            .max() ?? 0

        if totalSteps < previousMilestoneSteps {
            return 0
        }

        let progress = Double(totalSteps - previousMilestoneSteps) / Double(milestone.steps - previousMilestoneSteps)
        return max(0, min(1, progress))
    }

    // Legacy initializer for compatibility
    init(totalSteps: Int = 0, todaySteps: Int = 0, lastUpdated: Date = Date()) {
        self.stats = UserStats(
            todaySteps: todaySteps,
            yesterdaySteps: 0,
            totalSteps: totalSteps,
            lastUpdated: lastUpdated
        )
        self.lastUpdated = lastUpdated
    }

    // Full initializer
    init(stats: UserStats, lastUpdated: Date = Date()) {
        self.stats = stats
        self.lastUpdated = lastUpdated
    }
}

// MARK: - Design Constants

/// Consistent spacing and sizing
enum DesignConstants {
    // Spacing (8pt grid)
    static let spacing4: CGFloat = 4
    static let spacing8: CGFloat = 8
    static let spacing12: CGFloat = 12
    static let spacing16: CGFloat = 16
    static let spacing24: CGFloat = 24
    static let spacing32: CGFloat = 32
    static let spacing48: CGFloat = 48

    // Corner radius
    static let radiusSmall: CGFloat = 8
    static let radiusMedium: CGFloat = 16
    static let radiusLarge: CGFloat = 24

    // Colors - Intentional palette
    enum Colors {
        static let primary = Color(red: 0.22, green: 0.44, blue: 0.35)       // Deep forest green
        static let secondary = Color(red: 0.35, green: 0.58, blue: 0.48)     // Sage green
        static let accent = Color(red: 0.95, green: 0.78, blue: 0.35)        // Warm gold
        static let success = Color(red: 0.35, green: 0.68, blue: 0.50)       // Fresh green
        static let textPrimary = Color.white
        static let textSecondary = Color.white.opacity(0.7)
        static let textTertiary = Color.white.opacity(0.5)
        static let cardBackground = Color.white.opacity(0.15)
        static let cardBackgroundSolid = Color(red: 0.15, green: 0.18, blue: 0.22)
    }
}
