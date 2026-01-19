import SwiftUI
import StoreKit

struct ContentView: View {
    @StateObject private var viewModel = MeadowViewModel()
    @StateObject private var subscriptionService = SubscriptionService()
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var showPaywall = false

    var body: some View {
        ZStack {
            if hasCompletedOnboarding {
                // Main meadow view
                MeadowScreen(
                    viewModel: viewModel,
                    subscriptionService: subscriptionService,
                    showPaywall: $showPaywall
                )
            } else {
                // Onboarding flow
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.5)) {
                        hasCompletedOnboarding = true
                    }
                }
            }
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView(subscriptionService: subscriptionService)
        }
        .onAppear {
            subscriptionService.checkSubscriptionState()
        }
    }
}

// MARK: - Meadow Screen

struct MeadowScreen: View {
    @ObservedObject var viewModel: MeadowViewModel
    @ObservedObject var subscriptionService: SubscriptionService
    @Binding var showPaywall: Bool
    @State private var showSettings = false
    @State private var showMilestoneJourney = false

    var body: some View {
        ZStack {
            MeadowView(
                worldState: viewModel.worldState,
                onMilestonesTap: {
                    HapticsService.light()
                    showMilestoneJourney = true
                }
            )

            // Top bar with title centered at top, settings and badge below
            VStack(spacing: 8) {
                // App title - centered at top
                Text("Kora")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 0.3, green: 0.25, blue: 0.2))
                    .shadow(color: .white.opacity(0.6), radius: 2, x: 0, y: 1)
                    .padding(.top, 58)

                // Settings and subscription badge row
                HStack {
                    // Settings button
                    Button(action: {
                        HapticsService.light()
                        showSettings = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.white)
                            .padding(10)
                            .background(Color.black.opacity(0.2))
                            .clipShape(Circle())
                    }
                    .padding(.leading, 16)

                    Spacer()

                    SubscriptionBadge(
                        subscriptionService: subscriptionService,
                        onTap: {
                            HapticsService.light()
                            showPaywall = true
                        }
                    )
                    .padding(.trailing, 16)
                }

                Spacer()
            }

            // Loading indicator (subtle)
            if viewModel.isLoading {
                VStack {
                    Spacer()
                    ProgressView()
                        .tint(.white.opacity(0.5))
                        .padding(.bottom, 100)
                }
            }

            // Celebration overlay
            if viewModel.showCelebration, let celebration = viewModel.currentCelebration {
                CelebrationOverlay(
                    celebration: celebration,
                    onDismiss: { viewModel.dismissCelebration() }
                )
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.8).combined(with: .opacity),
                    removal: .opacity
                ))
                .zIndex(10)
            }

            // Trial expired overlay
            if case .expired = subscriptionService.subscriptionState {
                TrialExpiredOverlay(onSubscribe: { showPaywall = true })
            }
        }
        .task {
            await viewModel.refreshSteps()
        }
        .refreshable {
            await viewModel.refreshSteps()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(subscriptionService: subscriptionService)
        }
        .sheet(isPresented: $showMilestoneJourney) {
            MilestoneJourneyView(worldState: viewModel.worldState)
        }
    }
}

// MARK: - Milestone Journey View

struct MilestoneJourneyView: View {
    let worldState: WorldState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    // Header stats
                    VStack(spacing: DesignConstants.spacing8) {
                        Text(formatNumber(worldState.totalSteps))
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundColor(DesignConstants.Colors.primary)

                        Text("lifetime steps")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, DesignConstants.spacing32)

                    // Milestone list
                    VStack(spacing: 0) {
                        ForEach(Milestone.all) { milestone in
                            MilestoneRow(
                                milestone: milestone,
                                isAchieved: worldState.totalSteps >= milestone.steps,
                                isCurrent: milestone.id == worldState.currentMilestone.id,
                                progress: calculateProgress(for: milestone)
                            )

                            if milestone.id < Milestone.all.count - 1 {
                                MilestoneConnector(
                                    isComplete: worldState.totalSteps >= Milestone.all[milestone.id + 1].steps
                                )
                            }
                        }
                    }
                    .padding(.horizontal, DesignConstants.spacing24)
                    .padding(.bottom, DesignConstants.spacing48)
                }
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("Your Journey")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.medium)
                }
            }
        }
    }

    private func calculateProgress(for milestone: Milestone) -> Double {
        if worldState.totalSteps >= milestone.steps {
            return 1.0
        }

        let previousSteps = Milestone.all
            .filter { $0.id < milestone.id }
            .map { $0.steps }
            .max() ?? 0

        if worldState.totalSteps < previousSteps {
            return 0.0
        }

        return Double(worldState.totalSteps - previousSteps) / Double(milestone.steps - previousSteps)
    }

    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}

struct MilestoneRow: View {
    let milestone: Milestone
    let isAchieved: Bool
    let isCurrent: Bool
    let progress: Double

    var body: some View {
        HStack(spacing: DesignConstants.spacing16) {
            // Icon circle
            ZStack {
                Circle()
                    .fill(isAchieved ? DesignConstants.Colors.primary : Color.gray.opacity(0.2))
                    .frame(width: 48, height: 48)

                if isAchieved {
                    Image(systemName: milestone.icon)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(.white)
                } else {
                    Image(systemName: milestone.icon)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(.gray.opacity(0.4))
                }

                // Current indicator ring
                if isCurrent {
                    Circle()
                        .stroke(DesignConstants.Colors.accent, lineWidth: 3)
                        .frame(width: 56, height: 56)
                }
            }

            // Content
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(milestone.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(isAchieved ? .primary : .secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    if isCurrent {
                        Text("Current")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(DesignConstants.Colors.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(DesignConstants.Colors.accent.opacity(0.15))
                            .clipShape(Capsule())
                    }
                }

                Text(milestone.description)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)

                // Unlocks
                if !milestone.unlocks.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(milestone.unlocks.prefix(3), id: \.self) { element in
                            HStack(spacing: 2) {
                                Image(systemName: element.icon)
                                    .font(.system(size: 10))
                                Text(element.displayName)
                                    .font(.system(size: 10))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .foregroundColor(isAchieved ? DesignConstants.Colors.secondary : .gray)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                isAchieved
                                    ? DesignConstants.Colors.secondary.opacity(0.1)
                                    : Color.gray.opacity(0.1)
                            )
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 4)
                }
            }

            Spacer()

            // Steps badge
            VStack(alignment: .trailing, spacing: 2) {
                Text(milestone.formattedSteps)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(isAchieved ? DesignConstants.Colors.primary : .secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                if isAchieved {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(DesignConstants.Colors.success)
                }
            }
        }
        .padding(DesignConstants.spacing16)
        .background(
            RoundedRectangle(cornerRadius: DesignConstants.radiusMedium)
                .fill(isCurrent ? Color.white : Color(UIColor.secondarySystemGroupedBackground))
                .shadow(color: isCurrent ? Color.black.opacity(0.08) : .clear, radius: 8, y: 2)
        )
    }
}

struct MilestoneConnector: View {
    let isComplete: Bool

    var body: some View {
        HStack {
            Rectangle()
                .fill(isComplete ? DesignConstants.Colors.primary : Color.gray.opacity(0.2))
                .frame(width: 2, height: 24)
                .padding(.leading, 39)  // Align with center of circle

            Spacer()
        }
    }
}

// MARK: - Celebration Overlay

struct CelebrationOverlay: View {
    let celebration: CelebrationEvent
    let onDismiss: () -> Void
    @State private var showContent = false
    @State private var iconScale: CGFloat = 0.5

    /// Check if this is a major milestone (companion, campfire, cabin, legendary)
    private var isMajorMilestone: Bool {
        if case .milestoneReached(let milestone) = celebration.type {
            return milestone.isMajor
        }
        return false
    }

    var body: some View {
        if isMajorMilestone {
            MajorMilestoneCelebration(celebration: celebration, onDismiss: onDismiss)
        } else {
            standardCelebration
        }
    }

    private var standardCelebration: some View {
        ZStack {
            // Semi-transparent background
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }

            // Celebration card
            VStack(spacing: 16) {
                // Icon with animation
                ZStack {
                    // Glow effect
                    Circle()
                        .fill(iconColor.opacity(0.3))
                        .frame(width: 80, height: 80)
                        .blur(radius: 10)
                        .scaleEffect(showContent ? 1.2 : 0.8)

                    Circle()
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 70, height: 70)

                    Image(systemName: celebration.icon)
                        .font(.system(size: 28, weight: .medium))
                        .foregroundColor(iconColor)
                        .scaleEffect(iconScale)
                }
                .padding(.top, 8)

                // Title
                Text(celebration.title)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)

                // Message
                Text(celebration.message)
                    .font(.system(size: 15))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)

                // Dismiss hint
                Text("Tap anywhere to continue")
                    .font(.system(size: 12))
                    .foregroundColor(.gray.opacity(0.6))
                    .padding(.top, 8)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.white.opacity(0.4))

                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.3), lineWidth: 1)
                }
            )
            .shadow(color: Color.black.opacity(0.15), radius: 30, x: 0, y: 15)
            .padding(.horizontal, 40)
            .scaleEffect(showContent ? 1 : 0.9)
            .opacity(showContent ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                showContent = true
            }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.5).delay(0.1)) {
                iconScale = 1.0
            }
            // Haptic feedback
            HapticsService.success()
        }
    }

    private var iconColor: Color {
        switch celebration.type {
        case .stepsGained:
            return Color(red: 0.35, green: 0.65, blue: 0.45)
        case .milestoneReached:
            return Color(red: 0.95, green: 0.75, blue: 0.3)
        case .dailyGoal:
            return Color(red: 0.4, green: 0.7, blue: 0.9)
        case .streakMilestone:
            return Color(red: 1.0, green: 0.55, blue: 0.3)
        }
    }
}

// MARK: - Major Milestone Celebration (Full Screen)

struct MajorMilestoneCelebration: View {
    let celebration: CelebrationEvent
    let onDismiss: () -> Void

    @State private var showBackground = false
    @State private var showParticles = false
    @State private var showIcon = false
    @State private var showText = false
    @State private var iconPulse = false
    @State private var particlePhase: CGFloat = 0

    private var milestone: Milestone? {
        if case .milestoneReached(let m) = celebration.type {
            return m
        }
        return nil
    }

    var body: some View {
        ZStack {
            // Full-screen gradient background
            celebrationGradient
                .ignoresSafeArea()
                .opacity(showBackground ? 1 : 0)
                .onTapGesture { onDismiss() }

            // Particle effects
            if showParticles {
                CelebrationParticles(phase: particlePhase, milestone: milestone)
            }

            // Main content
            VStack(spacing: 32) {
                Spacer()

                // Large animated icon
                ZStack {
                    // Outer glow rings
                    ForEach(0..<3) { i in
                        Circle()
                            .stroke(iconGradient, lineWidth: 2)
                            .frame(width: 140 + CGFloat(i * 30), height: 140 + CGFloat(i * 30))
                            .opacity(showIcon ? 0.3 - Double(i) * 0.1 : 0)
                            .scaleEffect(iconPulse ? 1.1 : 1.0)
                    }

                    // Inner glow
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [milestoneColor.opacity(0.6), milestoneColor.opacity(0)],
                                center: .center,
                                startRadius: 20,
                                endRadius: 80
                            )
                        )
                        .frame(width: 160, height: 160)
                        .blur(radius: 20)

                    // Main icon circle
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [milestoneColor.opacity(0.9), milestoneColor],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 120, height: 120)
                        .shadow(color: milestoneColor.opacity(0.5), radius: 20)

                    // Icon
                    Image(systemName: milestone?.icon ?? "star.fill")
                        .font(.system(size: 50, weight: .medium))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.2), radius: 2, y: 2)
                }
                .scaleEffect(showIcon ? 1 : 0.3)
                .opacity(showIcon ? 1 : 0)

                // Text content
                VStack(spacing: 16) {
                    // Badge
                    Text("MILESTONE UNLOCKED")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundColor(.white.opacity(0.7))

                    // Title
                    Text(milestone?.name ?? celebration.title)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundColor(.white)

                    // Subtitle
                    Text(milestone?.description ?? celebration.message)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.8))

                    // Step count
                    if let m = milestone {
                        Text("\(m.formattedSteps) steps")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                            .padding(.top, 4)
                    }

                    // Unlocks preview
                    if let m = milestone, !m.unlocks.isEmpty {
                        VStack(spacing: 8) {
                            Text("You unlocked:")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))

                            HStack(spacing: 16) {
                                ForEach(m.unlocks.prefix(3), id: \.self) { element in
                                    VStack(spacing: 6) {
                                        Image(systemName: element.icon)
                                            .font(.system(size: 20))
                                            .foregroundColor(.white)

                                        Text(element.displayName)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(.white.opacity(0.7))
                                    }
                                }
                            }
                        }
                        .padding(.top, 16)
                    }
                }
                .opacity(showText ? 1 : 0)
                .offset(y: showText ? 0 : 20)

                Spacer()

                // Dismiss button
                Button(action: onDismiss) {
                    Text("Continue")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(milestoneColor)
                        .padding(.horizontal, 48)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
                }
                .opacity(showText ? 1 : 0)
                .padding(.bottom, 60)
            }
        }
        .onAppear {
            startAnimations()
            HapticsService.success()
        }
    }

    private func startAnimations() {
        // Background fade in
        withAnimation(.easeOut(duration: 0.5)) {
            showBackground = true
        }

        // Particles appear
        withAnimation(.easeOut(duration: 0.3).delay(0.2)) {
            showParticles = true
        }

        // Icon appears with bounce
        withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.3)) {
            showIcon = true
        }

        // Text slides up
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.5)) {
            showText = true
        }

        // Start pulsing
        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true).delay(0.8)) {
            iconPulse = true
        }

        // Animate particles
        withAnimation(.linear(duration: 20).repeatForever(autoreverses: false)) {
            particlePhase = 1
        }
    }

    private var celebrationGradient: LinearGradient {
        LinearGradient(
            colors: [
                milestoneColor.opacity(0.95),
                milestoneColor.opacity(0.8),
                milestoneColor.opacity(0.9)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var iconGradient: LinearGradient {
        LinearGradient(
            colors: [.white.opacity(0.5), .white.opacity(0.2)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var milestoneColor: Color {
        guard let m = milestone else {
            return DesignConstants.Colors.accent
        }

        switch m.id {
        case 7: // Companion (50K)
            return Color(red: 0.65, green: 0.5, blue: 0.35)
        case 8: // Sanctuary (100K)
            return Color(red: 0.9, green: 0.55, blue: 0.3)
        case 9: // Haven (250K)
            return Color(red: 0.4, green: 0.65, blue: 0.8)
        case 10: // Homestead (500K)
            return Color(red: 0.55, green: 0.45, blue: 0.35)
        case 11: // Legendary (1M)
            return Color(red: 0.5, green: 0.35, blue: 0.7)
        default:
            return DesignConstants.Colors.accent
        }
    }
}

// MARK: - Celebration Particles

struct CelebrationParticles: View {
    let phase: CGFloat
    let milestone: Milestone?

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Sparkles
                ForEach(0..<20, id: \.self) { i in
                    SparkleParticle(
                        index: i,
                        screenSize: geometry.size,
                        phase: phase
                    )
                }

                // Floating icons based on milestone
                if let m = milestone {
                    ForEach(0..<6, id: \.self) { i in
                        FloatingMilestoneIcon(
                            index: i,
                            icon: m.icon,
                            screenSize: geometry.size,
                            phase: phase
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

struct SparkleParticle: View {
    let index: Int
    let screenSize: CGSize
    let phase: CGFloat

    @State private var opacity: Double = 0

    var body: some View {
        Image(systemName: "sparkle")
            .font(.system(size: CGFloat(8 + index % 8)))
            .foregroundColor(.white)
            .opacity(opacity)
            .position(
                x: CGFloat((index * 47 + 23) % Int(screenSize.width)),
                y: screenSize.height * (1 - phase) + CGFloat((index * 67) % 100)
            )
            .onAppear {
                withAnimation(.easeInOut(duration: Double(1 + index % 2)).repeatForever(autoreverses: true)) {
                    opacity = Double(index % 3 + 2) / 5.0
                }
            }
    }
}

struct FloatingMilestoneIcon: View {
    let index: Int
    let icon: String
    let screenSize: CGSize
    let phase: CGFloat

    @State private var opacity: Double = 0
    @State private var rotation: Double = 0

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 24))
            .foregroundColor(.white.opacity(0.3))
            .rotationEffect(.degrees(rotation))
            .opacity(opacity)
            .position(
                x: CGFloat(40 + (index * 60) % Int(screenSize.width - 80)),
                y: screenSize.height * 0.2 + CGFloat((index * 80) % Int(screenSize.height * 0.5))
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                    opacity = 0.4
                    rotation = Double([-15, 15, -10, 10, -20, 20][index % 6])
                }
            }
    }
}

// MARK: - Subscription Badge

struct SubscriptionBadge: View {
    @ObservedObject var subscriptionService: SubscriptionService
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(subscriptionService.subscriptionState.displayText)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(badgeColor.opacity(0.8))
                .clipShape(Capsule())
        }
        .opacity(subscriptionService.subscriptionState == .unknown ? 0 : 1)
    }

    private var badgeColor: Color {
        switch subscriptionService.subscriptionState {
        case .trial:
            return Color(red: 0.3, green: 0.5, blue: 0.4)
        case .subscribed:
            return Color(red: 0.4, green: 0.6, blue: 0.5)
        case .expired:
            return Color(red: 0.6, green: 0.4, blue: 0.4)
        case .unknown:
            return .clear
        }
    }
}

// MARK: - Trial Expired Overlay

struct TrialExpiredOverlay: View {
    let onSubscribe: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.white)

                VStack(spacing: 8) {
                    Text("Your trial has ended")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(.white)

                    Text("Subscribe to keep your meadow growing")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.8))
                }

                Button(action: onSubscribe) {
                    Text("Continue Growing")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(Color(red: 0.3, green: 0.5, blue: 0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 40)
            }
            .padding(40)
        }
    }
}

// MARK: - Paywall View

struct PaywallView: View {
    @ObservedObject var subscriptionService: SubscriptionService
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProduct: SelectedProduct = .yearly
    @State private var isPurchasing = false
    @State private var errorMessage: String?

    private var storeKit: StoreKitService {
        subscriptionService.storeKitService
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.53, green: 0.81, blue: 0.92),
                    Color(red: 0.94, green: 0.94, blue: 0.86)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                Image(systemName: "sparkles")
                    .font(.system(size: 60))
                    .foregroundColor(.white)

                VStack(spacing: 12) {
                    Text("Kora Premium")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(.white)

                    Text("Watch your meadow flourish")
                        .font(.system(size: 17))
                        .foregroundColor(.white.opacity(0.9))
                }

                // Pricing options
                VStack(spacing: 16) {
                    if storeKit.isLoading && storeKit.products.isEmpty {
                        ProgressView()
                            .tint(.white)
                            .padding()
                    } else if let monthly = storeKit.monthlyProduct {
                        PricingOptionButton(
                            title: "Monthly",
                            price: monthly.displayPrice + "/month",
                            isSelected: selectedProduct == .monthly,
                            isPopular: false
                        ) {
                            selectedProduct = .monthly
                        }
                    } else {
                        // Fallback if products not loaded
                        PricingOptionButton(
                            title: "Monthly",
                            price: "$4.99/month",
                            isSelected: selectedProduct == .monthly,
                            isPopular: false
                        ) {
                            selectedProduct = .monthly
                        }
                    }

                    if let yearly = storeKit.yearlyProduct {
                        PricingOptionButton(
                            title: "Yearly",
                            price: yearly.displayPrice + "/year",
                            subtitle: "Save 25%",
                            isSelected: selectedProduct == .yearly,
                            isPopular: true
                        ) {
                            selectedProduct = .yearly
                        }
                    } else {
                        // Fallback if products not loaded
                        PricingOptionButton(
                            title: "Yearly",
                            price: "$44.99/year",
                            subtitle: "Save 25%",
                            isSelected: selectedProduct == .yearly,
                            isPopular: true
                        ) {
                            selectedProduct = .yearly
                        }
                    }
                }
                .padding(.horizontal, 24)

                // Error message
                if let error = errorMessage {
                    Text(error)
                        .font(.system(size: 14))
                        .foregroundColor(.red)
                        .padding(.horizontal, 40)
                }

                Spacer()

                VStack(spacing: 16) {
                    Button(action: purchase) {
                        HStack {
                            if isPurchasing {
                                ProgressView()
                                    .tint(Color(red: 0.3, green: 0.5, blue: 0.4))
                            }
                            Text(isPurchasing ? "Processing..." : "Subscribe")
                                .font(.system(size: 18, weight: .medium))
                        }
                        .foregroundColor(Color(red: 0.3, green: 0.5, blue: 0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                    }
                    .disabled(isPurchasing)

                    Button(action: restore) {
                        Text("Restore Purchases")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .disabled(isPurchasing)

                    Button(action: { dismiss() }) {
                        Text("Maybe later")
                            .font(.system(size: 16))
                            .foregroundColor(.white.opacity(0.7))
                    }
                    .disabled(isPurchasing)
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 50)
            }
        }
        .task {
            if storeKit.products.isEmpty {
                await storeKit.loadProducts()
            }
        }
    }

    private func purchase() {
        let product: Product?
        switch selectedProduct {
        case .monthly:
            product = storeKit.monthlyProduct
        case .yearly:
            product = storeKit.yearlyProduct
        }

        guard let product = product else {
            errorMessage = "Product not available"
            return
        }

        isPurchasing = true
        errorMessage = nil

        Task {
            let success = await storeKit.purchase(product)
            isPurchasing = false

            if success {
                subscriptionService.activateSubscription()
                dismiss()
            } else if let error = storeKit.errorMessage {
                errorMessage = error
            }
        }
    }

    private func restore() {
        isPurchasing = true
        errorMessage = nil

        Task {
            await storeKit.restorePurchases()
            isPurchasing = false

            if storeKit.hasActiveSubscription {
                subscriptionService.activateSubscription()
                dismiss()
            } else if let error = storeKit.errorMessage {
                errorMessage = error
            } else {
                errorMessage = "No active subscription found"
            }
        }
    }
}

enum SelectedProduct {
    case monthly
    case yearly
}

struct PricingOptionButton: View {
    let title: String
    let price: String
    var subtitle: String? = nil
    let isSelected: Bool
    let isPopular: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(title)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.white)

                        if isPopular {
                            Text("Best Value")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Color(red: 0.3, green: 0.5, blue: 0.4))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white)
                                .clipShape(Capsule())
                        }
                    }

                    HStack(spacing: 8) {
                        Text(price)
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.8))

                        if let subtitle = subtitle {
                            Text(subtitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color(red: 0.7, green: 1.0, blue: 0.8))
                        }
                    }
                }

                Spacer()

                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.5), lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 16, height: 16)
                    }
                }
            }
            .padding(16)
            .background(isSelected ? Color.white.opacity(0.25) : Color.white.opacity(0.15))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.white : Color.clear, lineWidth: 2)
            )
        }
    }
}

#Preview {
    ContentView()
}
