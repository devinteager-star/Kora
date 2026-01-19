import SwiftUI

// MARK: - World Configuration

/// Defines the expandable world sections based on step milestones
struct WorldSection {
    let startSteps: Int
    let width: CGFloat // Width in screen units
    let features: [UnlockableElement]

    static let sections: [WorldSection] = [
        // Starting area (0-10K)
        WorldSection(startSteps: 0, width: 1.0, features: [.basicGround, .grassPatches, .wildflowers]),
        // Growing meadow (10K-15K)
        WorldSection(startSteps: 10_000, width: 0.5, features: [.smallTrees, .butterflies, .tallGrass]),
        // Garden (15K-25K) - Tulips appear
        WorldSection(startSteps: 15_000, width: 0.5, features: [.tulips]),
        // Forest edge (25K-50K) - Daisies appear
        WorldSection(startSteps: 25_000, width: 0.8, features: [.tallTrees, .birds, .moreFlowers, .daisies]),
        // Companion territory (50K-75K) - Dog appears here
        WorldSection(startSteps: 50_000, width: 0.8, features: [.companionDog, .distantHills]),
        // Oasis (75K-100K) - Pond and sunflowers appear
        WorldSection(startSteps: 75_000, width: 0.8, features: [.pond, .sunflowers]),
        // Sanctuary (100K-250K) - Campfire & bench
        WorldSection(startSteps: 100_000, width: 1.0, features: [.campfire, .bench, .mountains]),
        // Haven (250K-500K) - Wildlife paradise
        WorldSection(startSteps: 250_000, width: 1.0, features: [.butterflySwarm, .birdFlock]),
        // Homestead (500K-1M) - Cabin
        WorldSection(startSteps: 500_000, width: 1.2, features: [.cabin, .pollen]),
        // Legendary (1M+) - Magical effects
        WorldSection(startSteps: 1_000_000, width: 1.5, features: [.shootingStar, .rainbow, .auroraEffects]),
    ]

    /// Calculate total world width based on current steps
    static func worldWidth(for steps: Int, screenWidth: CGFloat) -> CGFloat {
        var totalWidth: CGFloat = 0
        for section in sections {
            if steps >= section.startSteps {
                totalWidth += screenWidth * section.width
            }
        }
        return max(totalWidth, screenWidth) // Minimum one screen width
    }

    /// Get current section index
    static func currentSectionIndex(for steps: Int) -> Int {
        for (index, section) in sections.enumerated().reversed() {
            if steps >= section.startSteps {
                return index
            }
        }
        return 0
    }
}

// MARK: - Main Meadow View (Scrollable World)

struct MeadowView: View {
    let worldState: WorldState
    var onMilestonesTap: (() -> Void)? = nil

    @State private var scrollOffset: CGFloat = 0
    @State private var isDragging: Bool = false

    var body: some View {
        GeometryReader { geometry in
            let worldWidth = WorldSection.worldWidth(for: worldState.stats.totalSteps, screenWidth: geometry.size.width)
            let canScroll = worldWidth > geometry.size.width

            ZStack {
                // Fixed background layers (sky, sun, clouds)
                FixedBackgroundLayers(worldState: worldState, geometry: geometry)

                // Scrollable world content with parallax
                ScrollableWorldContent(
                    worldState: worldState,
                    geometry: geometry,
                    scrollOffset: scrollOffset,
                    worldWidth: worldWidth
                )
                .frame(width: worldWidth)
                .offset(x: canScroll ? -scrollOffset : 0)
                .gesture(
                    canScroll ? DragGesture()
                        .onChanged { value in
                            isDragging = true
                            let newOffset = scrollOffset - value.translation.width
                            scrollOffset = max(0, min(newOffset, worldWidth - geometry.size.width))
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                    : nil
                )

                // Fixed UI overlay (stats card)
                StepCounterCard(
                    worldState: worldState,
                    geometry: geometry,
                    onMilestonesTap: onMilestonesTap
                )

                // Scroll hint for new users
                if canScroll && !isDragging {
                    ScrollHint(geometry: geometry, scrollOffset: scrollOffset, maxScroll: worldWidth - geometry.size.width)
                }
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Scroll Hint

struct ScrollHint: View {
    let geometry: GeometryProxy
    let scrollOffset: CGFloat
    let maxScroll: CGFloat

    @State private var pulse: Bool = false

    var showLeftHint: Bool { scrollOffset > 50 }
    var showRightHint: Bool { scrollOffset < maxScroll - 50 }

    var body: some View {
        HStack {
            // Left hint
            if showLeftHint {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                    .opacity(pulse ? 0.6 : 0.3)
                    .padding(.leading, 8)
            }

            Spacer()

            // Right hint
            if showRightHint {
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                    .opacity(pulse ? 0.6 : 0.3)
                    .padding(.trailing, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

// MARK: - Fixed Background Layers (Don't scroll)

struct FixedBackgroundLayers: View {
    let worldState: WorldState
    let geometry: GeometryProxy

    var body: some View {
        ZStack {
            // Sky
            SkyLayer(timeOfDay: worldState.timeOfDay, geometry: geometry)

            // Sun/Moon (fixed position)
            CelestialBody(timeOfDay: worldState.timeOfDay, geometry: geometry)

            // Clouds (slow drift, independent of scroll)
            CloudSystem(geometry: geometry, timeOfDay: worldState.timeOfDay)

            // Light rays
            if worldState.timeOfDay == .morning || worldState.timeOfDay == .afternoon {
                SoftLightRays(timeOfDay: worldState.timeOfDay, geometry: geometry)
            }

            // Aurora for legendary milestone
            if worldState.isUnlocked(.auroraEffects) {
                AuroraEffect(geometry: geometry, timeOfDay: worldState.timeOfDay)
            }

            // Shooting star for legendary milestone
            if worldState.isUnlocked(.shootingStar) {
                ShootingStarLayer(geometry: geometry)
            }

            // Rainbow effect (appears occasionally)
            if worldState.isUnlocked(.rainbow) && worldState.timeOfDay == .afternoon {
                RainbowEffect(geometry: geometry)
            }
        }
    }
}

// MARK: - Scrollable World Content (Parallax layers)

struct ScrollableWorldContent: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    let scrollOffset: CGFloat
    let worldWidth: CGFloat

    var body: some View {
        ZStack {
            // Layer 1: Distant mountains (parallax 0.1x - slowest)
            if worldState.isUnlocked(.distantHills) {
                MountainLayer(
                    worldState: worldState,
                    geometry: geometry,
                    parallaxOffset: scrollOffset * 0.1
                )
                .frame(width: worldWidth)
            }

            // Layer 2: Hills (parallax 0.3x)
            HillsLayer(worldState: worldState, geometry: geometry)
                .frame(width: worldWidth)
                .offset(x: scrollOffset * 0.3)

            // Layer 4: Main trees (parallax 0.5x) - spread across world (reduced count for variety)
            if worldState.isUnlocked(.smallTrees) {
                TreeLayer(
                    count: max(4, 2 + worldState.currentMilestone.id / 2),
                    geometry: geometry,
                    worldState: worldState,
                    worldWidth: worldWidth
                )
                .frame(width: worldWidth)
                .offset(x: scrollOffset * 0.5)
            }

            // Layer 5: Ground with undulation (parallax 0.7x)
            GroundLayer(worldState: worldState, geometry: geometry, worldWidth: worldWidth)
                .frame(width: worldWidth)

            // Layer 6: Rocks scattered on ground
            RockLayer(geometry: geometry, worldState: worldState, worldWidth: worldWidth)
                .frame(width: worldWidth)

            // Layer 7: Bushes and shrubs (fill gaps between trees)
            BushLayer(geometry: geometry, worldState: worldState, worldWidth: worldWidth)
                .frame(width: worldWidth)

            // Layer 8: Tall grass patches
            if worldState.isUnlocked(.tallGrass) {
                TallGrassPatchLayer(geometry: geometry, worldState: worldState, worldWidth: worldWidth)
                    .frame(width: worldWidth)
            }

            // Layer 9: Grass (parallax 0.8x - moves with ground)
            if worldState.isUnlocked(.grassPatches) {
                EnhancedGrassLayer(worldState: worldState, geometry: geometry, worldWidth: worldWidth)
                    .frame(width: worldWidth)
            }

            // Layer 10: Flowers (parallax 0.85x) - spread across world
            if worldState.isUnlocked(.wildflowers) {
                FlowerClusterLayer(
                    clusterCount: max(8, 3 + worldState.currentMilestone.id),
                    geometry: geometry,
                    worldState: worldState,
                    worldWidth: worldWidth
                )
                .frame(width: worldWidth)
            }

            // Layer 10a: Tulips (15K milestone)
            if worldState.isUnlocked(.tulips) {
                TulipLayer(geometry: geometry, worldState: worldState, worldWidth: worldWidth)
                    .frame(width: worldWidth)
            }

            // Layer 10b: Daisies (25K milestone)
            if worldState.isUnlocked(.daisies) {
                DaisyLayer(geometry: geometry, worldState: worldState, worldWidth: worldWidth)
                    .frame(width: worldWidth)
            }

            // Layer 10c: Sunflowers (75K milestone)
            if worldState.isUnlocked(.sunflowers) {
                SunflowerLayer(geometry: geometry, worldState: worldState, worldWidth: worldWidth)
                    .frame(width: worldWidth)
            }

            // Layer 10d: Pond (75K milestone)
            if worldState.isUnlocked(.pond) {
                PondView(worldState: worldState, geometry: geometry, worldWidth: worldWidth)
            }

            // Layer 11: Companion dog (50K milestone) - in first screen area
            if worldState.isUnlocked(.companionDog) {
                CompanionDogView(worldState: worldState, geometry: geometry)
            }

            // Layer 9: Campfire & bench (100K milestone) - positioned further right
            if worldState.isUnlocked(.campfire) {
                CampfireView(worldState: worldState, geometry: geometry, worldWidth: worldWidth)
            }

            if worldState.isUnlocked(.bench) {
                BenchView(worldState: worldState, geometry: geometry, worldWidth: worldWidth)
            }

            // Layer 10: Cabin (500K milestone) - far right of world
            if worldState.isUnlocked(.cabin) {
                CabinView(worldState: worldState, geometry: geometry, worldWidth: worldWidth)
            }

            // Layer 11: Butterflies (foreground, moves faster)
            if worldState.isUnlocked(.butterflies) {
                ButterflyLayer(
                    count: worldState.isUnlocked(.butterflySwarm) ? 8 : min(3, worldState.currentMilestone.id / 2 + 1),
                    geometry: geometry
                )
            }

            // Layer 12: Birds
            if worldState.isUnlocked(.birds) {
                BirdLayer(geometry: geometry)
            }

            // Layer 13: Bird flock (250K)
            if worldState.isUnlocked(.birdFlock) {
                BirdFlockView(geometry: geometry)
            }

            // Layer 14: Floating particles
            if worldState.isUnlocked(.pollen) {
                ParticleSystem(geometry: geometry, timeOfDay: worldState.timeOfDay)
            }

            // Atmospheric fog for depth
            AtmosphericFog(worldState: worldState, geometry: geometry)
        }
    }
}

// MARK: - Atmospheric Fog (Depth effect)

struct AtmosphericFog: View {
    let worldState: WorldState
    let geometry: GeometryProxy

    var body: some View {
        VStack {
            // Top fog (horizon)
            LinearGradient(
                colors: [
                    worldState.timeOfDay.fogColor.opacity(0.3),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: geometry.size.height * 0.25)

            Spacer()

            // Bottom fog (ground mist)
            LinearGradient(
                colors: [
                    Color.clear,
                    worldState.timeOfDay.fogColor.opacity(0.15)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: geometry.size.height * 0.15)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Aurora Effect (1M milestone)

struct AuroraEffect: View {
    let geometry: GeometryProxy
    let timeOfDay: TimeOfDay

    @State private var phase: Double = 0

    var body: some View {
        if timeOfDay == .night || timeOfDay == .dusk {
            Canvas { context, size in
                // Draw wavy aurora bands
                for band in 0..<3 {
                    let yBase = size.height * (0.1 + Double(band) * 0.08)
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: yBase))

                    for x in stride(from: 0, through: size.width, by: 10) {
                        let waveY = sin((x / 80) + phase + Double(band)) * 20
                        path.addLine(to: CGPoint(x: x, y: yBase + waveY))
                    }

                    path.addLine(to: CGPoint(x: size.width, y: yBase + 40))
                    path.addLine(to: CGPoint(x: 0, y: yBase + 40))
                    path.closeSubpath()

                    let colors: [Color] = [
                        Color(red: 0.3, green: 0.9, blue: 0.5),
                        Color(red: 0.4, green: 0.6, blue: 0.9),
                        Color(red: 0.6, green: 0.3, blue: 0.8)
                    ]

                    context.fill(path, with: .color(colors[band].opacity(0.25)))
                }
            }
            .blur(radius: 20)
            .onAppear {
                withAnimation(.linear(duration: 15).repeatForever(autoreverses: false)) {
                    phase = .pi * 2
                }
            }
        }
    }
}

// MARK: - Shooting Star Layer (1M milestone)

struct ShootingStarLayer: View {
    let geometry: GeometryProxy

    @State private var showStar: Bool = false
    @State private var starX: CGFloat = 0
    @State private var starY: CGFloat = 0

    var body: some View {
        Group {
            if showStar {
                ShootingStar()
                    .position(x: starX, y: starY)
            }
        }
        .onAppear {
            scheduleNextStar()
        }
    }

    func scheduleNextStar() {
        // Random delay between 10-30 seconds
        let delay = Double.random(in: 10...30)

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            // Random starting position in upper portion
            starX = CGFloat.random(in: geometry.size.width * 0.2...geometry.size.width * 0.8)
            starY = CGFloat.random(in: geometry.size.height * 0.05...geometry.size.height * 0.2)
            showStar = true

            // Animate across screen
            withAnimation(.linear(duration: 1.5)) {
                starX += 150
                starY += 100
            }

            // Hide after animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                showStar = false
                scheduleNextStar()
            }
        }
    }
}

struct ShootingStar: View {
    var body: some View {
        ZStack {
            // Tail
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [.white, .white.opacity(0.5), .clear],
                        startPoint: .trailing,
                        endPoint: .leading
                    )
                )
                .frame(width: 60, height: 2)
                .offset(x: -30)

            // Head
            Circle()
                .fill(Color.white)
                .frame(width: 4, height: 4)
                .shadow(color: .white, radius: 4)
        }
        .rotationEffect(.degrees(35))
    }
}

// MARK: - Rainbow Effect (1M milestone)

struct RainbowEffect: View {
    let geometry: GeometryProxy

    @State private var opacity: Double = 0

    var body: some View {
        Canvas { context, size in
            let centerX = size.width * 0.3
            let centerY = size.height * 0.6
            let radius: CGFloat = 200

            // Draw rainbow arcs
            let colors: [Color] = [
                .red.opacity(0.3),
                .orange.opacity(0.3),
                .yellow.opacity(0.3),
                .green.opacity(0.3),
                .blue.opacity(0.3),
                .purple.opacity(0.3)
            ]

            for (index, color) in colors.enumerated() {
                let arcRadius = radius + CGFloat(index * 8)
                let path = Path { p in
                    p.addArc(
                        center: CGPoint(x: centerX, y: centerY),
                        radius: arcRadius,
                        startAngle: .degrees(180),
                        endAngle: .degrees(0),
                        clockwise: false
                    )
                }
                context.stroke(path, with: .color(color), lineWidth: 8)
            }
        }
        .blur(radius: 3)
        .opacity(opacity)
        .onAppear {
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                opacity = 0.7
            }
        }
    }
}

// MARK: - Companion Dog (50K milestone)
// Side-view golden retriever style dog - minimalist but clearly canine

struct CompanionDogView: View {
    let worldState: WorldState
    let geometry: GeometryProxy

    @State private var tailWag: Double = 0
    @State private var breathe: Double = 0
    @State private var earPerk: Double = 0

    // Golden retriever colors
    var mainColor: Color {
        let ambient = worldState.timeOfDay.ambientLight
        return Color(red: 0.85 * ambient, green: 0.68 * ambient, blue: 0.42 * ambient)
    }

    var darkColor: Color {
        let ambient = worldState.timeOfDay.ambientLight
        return Color(red: 0.72 * ambient, green: 0.55 * ambient, blue: 0.32 * ambient)
    }

    var lightColor: Color {
        let ambient = worldState.timeOfDay.ambientLight
        return Color(red: 0.92 * ambient, green: 0.78 * ambient, blue: 0.55 * ambient)
    }

    var body: some View {
        ZStack {
            // Ground shadow
            Ellipse()
                .fill(Color.black.opacity(0.15))
                .frame(width: 50, height: 10)
                .offset(y: 24)
                .blur(radius: 3)

            // === SIDE VIEW DOG (facing right) ===

            // Tail (attached to back of body, wagging upward)
            Capsule()
                .fill(mainColor)
                .frame(width: 6, height: 16)
                .rotationEffect(.degrees(-50 + tailWag * 25), anchor: .bottom)
                .offset(x: -18, y: -3)

            // Back legs (behind body)
            // Back leg - rear
            Capsule()
                .fill(darkColor)
                .frame(width: 7, height: 18)
                .rotationEffect(.degrees(5))
                .offset(x: -16, y: 13)

            // Body - horizontal oval (dog body shape)
            Ellipse()
                .fill(mainColor)
                .frame(width: 44, height: 24)
                .scaleEffect(y: 1 + breathe * 0.015)

            // Lighter belly
            Ellipse()
                .fill(lightColor)
                .frame(width: 30, height: 14)
                .offset(y: 5)

            // Front legs
            // Front leg - forward
            Capsule()
                .fill(mainColor)
                .frame(width: 7, height: 19)
                .offset(x: 13, y: 13)

            // Front leg - back
            Capsule()
                .fill(darkColor)
                .frame(width: 7, height: 18)
                .offset(x: 6, y: 13)

            // Back leg - front (visible one)
            Capsule()
                .fill(mainColor)
                .frame(width: 7, height: 18)
                .rotationEffect(.degrees(-5))
                .offset(x: -11, y: 13)

            // Neck
            Ellipse()
                .fill(mainColor)
                .frame(width: 16, height: 21)
                .offset(x: 20, y: -6)

            // Head (side profile - elongated)
            ZStack {
                // Main head
                Ellipse()
                    .fill(mainColor)
                    .frame(width: 21, height: 18)

                // Snout (protruding forward)
                Ellipse()
                    .fill(mainColor)
                    .frame(width: 15, height: 10)
                    .offset(x: 9, y: 3)

                // Lighter muzzle
                Ellipse()
                    .fill(lightColor)
                    .frame(width: 10, height: 7)
                    .offset(x: 10, y: 4)

                // Ear (floppy, on top-back of head)
                Ellipse()
                    .fill(darkColor)
                    .frame(width: 10, height: 13)
                    .rotationEffect(.degrees(-15 - earPerk * 10))
                    .offset(x: -6, y: -4)

                // Nose (at tip of snout)
                Ellipse()
                    .fill(Color(red: 0.15, green: 0.12, blue: 0.1))
                    .frame(width: 6, height: 4)
                    .offset(x: 15, y: 3)

                // Eye (small, almond shaped, positioned on head)
                ZStack {
                    Ellipse()
                        .fill(Color(red: 0.2, green: 0.15, blue: 0.1))
                        .frame(width: 4, height: 4)
                    // Small eye shine
                    Circle()
                        .fill(Color.white.opacity(0.4))
                        .frame(width: 1.5, height: 1.5)
                        .offset(x: -0.5, y: -0.5)
                }
                .offset(x: 3, y: -1)

                // Mouth line (subtle)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 7, y: 0))
                }
                .stroke(darkColor.opacity(0.5), lineWidth: 0.8)
                .frame(width: 7, height: 1)
                .offset(x: 12, y: 6)
            }
            .offset(x: 28, y: -10)
        }
        .position(x: geometry.size.width * 0.22, y: geometry.size.height * 0.58)
        .onAppear {
            // Tail wagging
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true)) {
                tailWag = 1
            }

            // Breathing
            withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) {
                breathe = 1
            }

            // Occasional ear perk
            scheduleEarPerk()
        }
    }

    func scheduleEarPerk() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 3...7)) {
            withAnimation(.easeInOut(duration: 0.2)) {
                earPerk = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    earPerk = 0
                }
                scheduleEarPerk()
            }
        }
    }
}

// MARK: - Campfire (100K milestone)

struct CampfireView: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var worldWidth: CGFloat = 0

    @State private var flicker: Double = 0

    // Position campfire in the expanded world area
    var campfireX: CGFloat {
        // Place campfire at about 1.5 screen widths in (visible when scrolling right)
        let basePosition = geometry.size.width * 1.3
        return min(basePosition, worldWidth > 0 ? worldWidth * 0.4 : basePosition)
    }

    var body: some View {
        ZStack {
            // Glow on ground
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.orange.opacity(0.3 + flicker * 0.1),
                            Color.orange.opacity(0.1),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 60
                    )
                )
                .frame(width: 120, height: 40)
                .offset(y: 20)

            // Log pile
            HStack(spacing: -8) {
                Capsule()
                    .fill(Color(red: 0.35, green: 0.22, blue: 0.12))
                    .frame(width: 35, height: 10)
                    .rotationEffect(.degrees(-15))

                Capsule()
                    .fill(Color(red: 0.4, green: 0.25, blue: 0.14))
                    .frame(width: 35, height: 10)
                    .rotationEffect(.degrees(15))
            }
            .offset(y: 15)

            // Flames
            ZStack {
                // Outer flame (orange)
                FlameShape()
                    .fill(
                        LinearGradient(
                            colors: [.red, .orange, .yellow],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 30 + flicker * 5, height: 40 + flicker * 8)
                    .opacity(0.8)

                // Inner flame (yellow)
                FlameShape()
                    .fill(
                        LinearGradient(
                            colors: [.orange, .yellow, .white],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 18 + flicker * 3, height: 28 + flicker * 5)
            }
            .offset(y: -10)

            // Sparks
            ForEach(0..<5, id: \.self) { i in
                Circle()
                    .fill(Color.orange)
                    .frame(width: 2, height: 2)
                    .offset(
                        x: CGFloat.random(in: -15...15),
                        y: CGFloat.random(in: (-40)...(-20)) - flicker * 10
                    )
                    .opacity(0.7 - Double(i) * 0.1)
            }
        }
        .position(x: campfireX, y: geometry.size.height * 0.58)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true)) {
                flicker = 1
            }
        }
    }
}

struct FlameShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: w * 0.5, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: w * 0.15, y: h * 0.7),
            control: CGPoint(x: w * 0.1, y: h * 0.3)
        )
        path.addQuadCurve(
            to: CGPoint(x: w * 0.5, y: h),
            control: CGPoint(x: w * 0.3, y: h * 0.9)
        )
        path.addQuadCurve(
            to: CGPoint(x: w * 0.85, y: h * 0.7),
            control: CGPoint(x: w * 0.7, y: h * 0.9)
        )
        path.addQuadCurve(
            to: CGPoint(x: w * 0.5, y: 0),
            control: CGPoint(x: w * 0.9, y: h * 0.3)
        )

        return path
    }
}

// MARK: - Bench (100K milestone)

struct BenchView: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var worldWidth: CGFloat = 0

    let woodColor = Color(red: 0.45, green: 0.32, blue: 0.2)

    // Position bench near the campfire
    var benchX: CGFloat {
        let basePosition = geometry.size.width * 1.15
        return min(basePosition, worldWidth > 0 ? worldWidth * 0.35 : basePosition)
    }

    var body: some View {
        ZStack {
            // Shadow
            Ellipse()
                .fill(Color.black.opacity(0.12))
                .frame(width: 60, height: 10)
                .offset(y: 22)
                .blur(radius: 2)

            // Legs
            HStack(spacing: 40) {
                Rectangle()
                    .fill(woodColor.opacity(0.8))
                    .frame(width: 4, height: 16)
                    .offset(y: 10)

                Rectangle()
                    .fill(woodColor.opacity(0.8))
                    .frame(width: 4, height: 16)
                    .offset(y: 10)
            }

            // Seat
            RoundedRectangle(cornerRadius: 2)
                .fill(woodColor)
                .frame(width: 55, height: 6)

            // Back support
            RoundedRectangle(cornerRadius: 2)
                .fill(woodColor.opacity(0.9))
                .frame(width: 50, height: 4)
                .offset(y: -12)

            RoundedRectangle(cornerRadius: 2)
                .fill(woodColor.opacity(0.85))
                .frame(width: 50, height: 4)
                .offset(y: -20)
        }
        .position(x: benchX, y: geometry.size.height * 0.54)
    }
}

// MARK: - Cabin (500K milestone)

struct CabinView: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var worldWidth: CGFloat = 0

    // Position cabin far into the expanded world
    var cabinX: CGFloat {
        // Place cabin at about 70% into the world
        if worldWidth > geometry.size.width * 2 {
            return worldWidth * 0.7
        }
        return geometry.size.width * 1.8
    }

    var body: some View {
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Shadow
            Ellipse()
                .fill(Color.black.opacity(0.15))
                .frame(width: 90, height: 15)
                .offset(y: 45)
                .blur(radius: 4)

            // Cabin body
            VStack(spacing: 0) {
                // Roof
                TriangleShape()
                    .fill(Color(red: 0.4 * ambient, green: 0.28 * ambient, blue: 0.18 * ambient))
                    .frame(width: 90, height: 35)

                // Walls
                Rectangle()
                    .fill(Color(red: 0.55 * ambient, green: 0.4 * ambient, blue: 0.25 * ambient))
                    .frame(width: 70, height: 45)
                    .overlay(
                        // Window
                        ZStack {
                            Rectangle()
                                .fill(Color.yellow.opacity(worldState.timeOfDay == .night ? 0.8 : 0.3))
                                .frame(width: 18, height: 18)

                            // Window frame
                            VStack(spacing: 7) {
                                Rectangle().fill(Color(red: 0.3, green: 0.2, blue: 0.12)).frame(height: 1.5)
                                Rectangle().fill(Color(red: 0.3, green: 0.2, blue: 0.12)).frame(height: 1.5)
                            }
                            .frame(width: 18, height: 18)

                            HStack(spacing: 7) {
                                Rectangle().fill(Color(red: 0.3, green: 0.2, blue: 0.12)).frame(width: 1.5)
                                Rectangle().fill(Color(red: 0.3, green: 0.2, blue: 0.12)).frame(width: 1.5)
                            }
                            .frame(width: 18, height: 18)
                        }
                        .offset(x: -15, y: -5)
                    )
                    .overlay(
                        // Door
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.35 * ambient, green: 0.22 * ambient, blue: 0.12 * ambient))
                            .frame(width: 14, height: 28)
                            .overlay(
                                Circle()
                                    .fill(Color.yellow.opacity(0.6))
                                    .frame(width: 3, height: 3)
                                    .offset(x: 4)
                            )
                            .offset(x: 18, y: 8)
                    )
            }

            // Chimney
            Rectangle()
                .fill(Color(red: 0.5 * ambient, green: 0.35 * ambient, blue: 0.25 * ambient))
                .frame(width: 12, height: 20)
                .offset(x: 20, y: -50)

            // Smoke
            if worldState.timeOfDay == .night || worldState.timeOfDay == .dusk {
                SmokeParticles()
                    .offset(x: 20, y: -65)
            }
        }
        .position(x: cabinX, y: geometry.size.height * 0.42)
    }
}

struct TriangleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: 0))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct SmokeParticles: View {
    @State private var particles: [(id: Int, offset: CGSize, opacity: Double)] = []

    var body: some View {
        ZStack {
            ForEach(particles, id: \.id) { particle in
                Circle()
                    .fill(Color.gray.opacity(particle.opacity))
                    .frame(width: 8, height: 8)
                    .offset(particle.offset)
                    .blur(radius: 2)
            }
        }
        .onAppear {
            startSmoke()
        }
    }

    func startSmoke() {
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            let newId = Int.random(in: 0...1000)
            particles.append((id: newId, offset: .zero, opacity: 0.4))

            withAnimation(.easeOut(duration: 3)) {
                if let index = particles.firstIndex(where: { $0.id == newId }) {
                    particles[index].offset = CGSize(
                        width: CGFloat.random(in: -20...20),
                        height: -40
                    )
                    particles[index].opacity = 0
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                particles.removeAll { $0.id == newId }
            }
        }
    }
}

// MARK: - Bird Flock (250K milestone)

struct BirdFlockView: View {
    let geometry: GeometryProxy

    var body: some View {
        ForEach(0..<6, id: \.self) { index in
            FlockBird(index: index, geometry: geometry)
        }
    }
}

struct FlockBird: View {
    let index: Int
    let geometry: GeometryProxy

    @State private var xOffset: CGFloat = 0
    @State private var yOffset: CGFloat = 0
    @State private var wingAngle: Double = 0

    var body: some View {
        BirdShape(wingAngle: wingAngle)
            .fill(Color.black.opacity(0.4))
            .frame(width: 12, height: 5)
            .position(
                x: CGFloat(index % 3) * 25 + xOffset,
                y: geometry.size.height * 0.18 + CGFloat(index / 3) * 15 + yOffset
            )
            .onAppear {
                // Formation offset
                xOffset = -50 + CGFloat(index % 3) * 25

                // Wing flap
                withAnimation(.easeInOut(duration: 0.25 + Double(index) * 0.02).repeatForever(autoreverses: true)) {
                    wingAngle = 30
                }

                // Flight path
                withAnimation(.linear(duration: Double(25 + index * 2)).repeatForever(autoreverses: false)) {
                    xOffset = geometry.size.width + 100
                }

                // Slight vertical wave
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                    yOffset = CGFloat([-10, 10, -8, 8, -12, 12][index % 6])
                }
            }
    }
}

// MARK: - Sky Layer

struct SkyLayer: View {
    let timeOfDay: TimeOfDay
    let geometry: GeometryProxy

    var body: some View {
        LinearGradient(
            colors: timeOfDay.skyColors,
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay {
            if timeOfDay == .night || timeOfDay == .dusk {
                StarsView(opacity: timeOfDay == .night ? 0.8 : 0.25)
            }
        }
    }
}

struct StarsView: View {
    let opacity: Double
    @State private var twinkle = false

    var body: some View {
        Canvas { context, size in
            for i in 0..<40 {
                let x = CGFloat((i * 73 + 17) % Int(size.width))
                let y = CGFloat((i * 41 + 23) % Int(size.height * 0.5))
                let starSize = CGFloat(1 + (i % 2))

                context.opacity = opacity * (twinkle ? 0.4 : 0.9) * Double((i % 5 + 6)) / 11
                context.fill(
                    Circle().path(in: CGRect(x: x, y: y, width: starSize, height: starSize)),
                    with: .color(.white)
                )
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) {
                twinkle = true
            }
        }
    }
}

// MARK: - Celestial Body (Sun/Moon)

struct CelestialBody: View {
    let timeOfDay: TimeOfDay
    let geometry: GeometryProxy
    @State private var pulse = false

    var body: some View {
        let size: CGFloat = timeOfDay == .night ? 50 : 70
        let xPosition = geometry.size.width * 0.78
        let yPosition = geometry.size.height * timeOfDay.sunPosition

        ZStack {
            // Soft outer glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            timeOfDay.sunColor.opacity(0.25),
                            timeOfDay.sunColor.opacity(0.08),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: size * 0.5,
                        endRadius: size * 2.5
                    )
                )
                .frame(width: size * 5, height: size * 5)
                .scaleEffect(pulse ? 1.03 : 1.0)

            // Main body
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            timeOfDay.sunColor,
                            timeOfDay.sunColor.opacity(0.85)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.5
                    )
                )
                .frame(width: size, height: size)

            // Moon craters (night only)
            if timeOfDay == .night {
                MoonCraters(size: size)
            }
        }
        .position(x: xPosition, y: yPosition)
        .onAppear {
            withAnimation(.easeInOut(duration: 5).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct MoonCraters: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.gray.opacity(0.15))
                .frame(width: size * 0.18, height: size * 0.18)
                .offset(x: -size * 0.12, y: -size * 0.08)

            Circle()
                .fill(Color.gray.opacity(0.1))
                .frame(width: size * 0.12, height: size * 0.12)
                .offset(x: size * 0.08, y: size * 0.12)

            Circle()
                .fill(Color.gray.opacity(0.08))
                .frame(width: size * 0.08, height: size * 0.08)
                .offset(x: size * 0.15, y: -size * 0.15)
        }
    }
}

// MARK: - Soft Light Rays (replaces harsh god rays)

struct SoftLightRays: View {
    let timeOfDay: TimeOfDay
    let geometry: GeometryProxy
    @State private var rayOpacity: Double = 0.15

    var body: some View {
        let sunX = geometry.size.width * 0.78
        let sunY = geometry.size.height * timeOfDay.sunPosition

        Canvas { context, size in
            // Just 3 soft, wide rays
            let angles: [Double] = [.pi * 0.55, .pi * 0.65, .pi * 0.75]

            for angle in angles {
                let length = size.height * 0.6

                var path = Path()
                path.move(to: CGPoint(x: sunX, y: sunY))

                let endX = sunX + cos(angle) * length
                let endY = sunY + sin(angle) * length

                path.addLine(to: CGPoint(x: endX, y: endY))

                context.stroke(
                    path,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color.white.opacity(rayOpacity),
                            Color.clear
                        ]),
                        startPoint: CGPoint(x: sunX, y: sunY),
                        endPoint: CGPoint(x: endX, y: endY)
                    ),
                    lineWidth: 80
                )
            }
        }
        .blendMode(.softLight)
        .onAppear {
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                rayOpacity = 0.25
            }
        }
    }
}

// MARK: - Cloud System

struct CloudSystem: View {
    let geometry: GeometryProxy
    let timeOfDay: TimeOfDay

    var body: some View {
        ZStack {
            // Far clouds (slowest, highest)
            ForEach(0..<2, id: \.self) { index in
                SoftCloud(
                    index: index,
                    layer: .far,
                    geometry: geometry,
                    timeOfDay: timeOfDay
                )
            }

            // Mid clouds
            ForEach(0..<2, id: \.self) { index in
                SoftCloud(
                    index: index,
                    layer: .mid,
                    geometry: geometry,
                    timeOfDay: timeOfDay
                )
            }

            // Near clouds (fastest)
            ForEach(0..<2, id: \.self) { index in
                SoftCloud(
                    index: index,
                    layer: .near,
                    geometry: geometry,
                    timeOfDay: timeOfDay
                )
            }
        }
    }
}

enum CloudDepthLayer {
    case far, mid, near

    var speed: Double {
        switch self {
        case .far: return 80
        case .mid: return 50
        case .near: return 30
        }
    }

    var scale: CGFloat {
        switch self {
        case .far: return 0.6
        case .mid: return 0.8
        case .near: return 1.0
        }
    }

    var opacity: Double {
        switch self {
        case .far: return 0.35
        case .mid: return 0.5
        case .near: return 0.7
        }
    }

    var yPosition: CGFloat {
        switch self {
        case .far: return 0.08
        case .mid: return 0.12
        case .near: return 0.18
        }
    }
}

struct SoftCloud: View {
    let index: Int
    let layer: CloudDepthLayer
    let geometry: GeometryProxy
    let timeOfDay: TimeOfDay
    @State private var offset: CGFloat = 0

    var yPosition: CGFloat {
        geometry.size.height * (layer.yPosition + CGFloat(index) * 0.04)
    }

    var body: some View {
        let startX = CGFloat(index) * geometry.size.width * 0.6 - 150

        SoftCloudShape(scale: layer.scale, color: cloudColor)
            .opacity(layer.opacity * (timeOfDay == .night ? 0.25 : 1.0))
            .position(x: startX + offset, y: yPosition)
            .onAppear {
                withAnimation(
                    .linear(duration: layer.speed)
                    .repeatForever(autoreverses: false)
                ) {
                    offset = geometry.size.width + 300
                }
            }
    }

    var cloudColor: Color {
        switch timeOfDay {
        case .sunset: return Color(red: 1.0, green: 0.92, blue: 0.88)
        case .dawn: return Color(red: 1.0, green: 0.94, blue: 0.90)
        case .night, .dusk: return Color(red: 0.5, green: 0.5, blue: 0.6)
        default: return .white
        }
    }
}

struct SoftCloudShape: View {
    let scale: CGFloat
    var color: Color = .white

    var body: some View {
        ZStack {
            // Softer cloud with overlapping ellipses and blur
            Ellipse()
                .fill(color.opacity(0.8))
                .frame(width: 70 * scale, height: 40 * scale)
                .offset(x: -25 * scale)

            Ellipse()
                .fill(color)
                .frame(width: 90 * scale, height: 50 * scale)

            Ellipse()
                .fill(color.opacity(0.9))
                .frame(width: 75 * scale, height: 42 * scale)
                .offset(x: 30 * scale, y: 5 * scale)

            Ellipse()
                .fill(color.opacity(0.7))
                .frame(width: 55 * scale, height: 35 * scale)
                .offset(x: 55 * scale, y: 8 * scale)
        }
        .blur(radius: 2 * scale)
    }
}

// MARK: - Mountain Layer

struct MountainLayer: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    let parallaxOffset: CGFloat

    var body: some View {
        ZStack {
            // Far mountains - softer, more atmospheric
            SoftMountainRange(
                baseHeight: 0.32,
                color: mountainColor(distance: 0.85),
                geometry: geometry
            )
            .offset(x: parallaxOffset * 0.5)
            .opacity(worldState.isUnlocked(.distantHills) ? 1 : 0)

            // Mid mountains
            if worldState.isUnlocked(.mountains) {
                SoftMountainRange(
                    baseHeight: 0.38,
                    color: mountainColor(distance: 0.65),
                    geometry: geometry
                )
                .offset(x: parallaxOffset * 0.7)
            }

            // Snow peaks
            if worldState.isUnlocked(.snowPeaks) {
                SnowPeaks(geometry: geometry)
                    .offset(x: parallaxOffset * 0.5)
            }
        }
    }

    func mountainColor(distance: Double) -> Color {
        let timeOfDay = worldState.timeOfDay
        let ambient = timeOfDay.ambientLight

        switch timeOfDay {
        case .sunset, .dawn:
            return Color(
                red: 0.55 * ambient + 0.25 * distance,
                green: 0.45 * ambient + 0.15 * distance,
                blue: 0.55 * ambient + 0.1 * distance
            )
        case .night, .dusk:
            return Color(
                red: 0.18 + 0.08 * distance,
                green: 0.18 + 0.08 * distance,
                blue: 0.28 + 0.1 * distance
            )
        default:
            return Color(
                red: 0.45 + 0.18 * distance,
                green: 0.52 + 0.15 * distance,
                blue: 0.62 + 0.12 * distance
            )
        }
    }
}

struct SoftMountainRange: View {
    let baseHeight: CGFloat
    let color: Color
    let geometry: GeometryProxy

    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: -20, y: size.height))

            // Smoother mountain curves
            let points: [(CGFloat, CGFloat)] = [
                (0.0, 0.6),
                (0.15, 0.85),
                (0.3, 0.7),
                (0.45, 0.95),
                (0.6, 0.75),
                (0.75, 0.9),
                (0.9, 0.65),
                (1.0, 0.8)
            ]

            for (i, point) in points.enumerated() {
                let x = size.width * point.0
                let y = size.height * (1 - baseHeight * point.1)

                if i == 0 {
                    path.addLine(to: CGPoint(x: x, y: y))
                } else {
                    let prevPoint = points[i - 1]
                    let prevX = size.width * prevPoint.0
                    let controlX = (prevX + x) / 2
                    path.addQuadCurve(
                        to: CGPoint(x: x, y: y),
                        control: CGPoint(x: controlX, y: min(y, size.height * (1 - baseHeight * prevPoint.1)) - 15)
                    )
                }
            }

            path.addLine(to: CGPoint(x: size.width + 20, y: size.height))
            path.closeSubpath()

            context.fill(path, with: .color(color))
        }
    }
}

struct SnowPeaks: View {
    let geometry: GeometryProxy

    var body: some View {
        Canvas { context, size in
            let peaks = [(0.18, 0.28), (0.47, 0.32), (0.78, 0.27)]

            for (xRatio, heightRatio) in peaks {
                let x = size.width * xRatio
                let peakY = size.height * (1 - heightRatio - 0.12)
                let snowHeight = size.height * 0.04

                var path = Path()
                path.move(to: CGPoint(x: x, y: peakY))
                path.addLine(to: CGPoint(x: x - 25, y: peakY + snowHeight))
                path.addQuadCurve(
                    to: CGPoint(x: x + 25, y: peakY + snowHeight),
                    control: CGPoint(x: x, y: peakY + snowHeight * 0.4)
                )
                path.closeSubpath()

                context.fill(path, with: .color(.white.opacity(0.85)))
            }
        }
    }
}

// MARK: - Hills Layer with Soft Transitions

struct HillsLayer: View {
    let worldState: WorldState
    let geometry: GeometryProxy

    var body: some View {
        ZStack {
            // Back hill with gradient fade - taller hills
            SoftHill(
                height: 0.48,
                colors: hillGradient(layer: 0),
                geometry: geometry
            )

            // Front hill - taller
            SoftHill(
                height: 0.42,
                colors: hillGradient(layer: 1),
                geometry: geometry
            )
            .offset(y: 15)
        }
    }

    func hillGradient(layer: Int) -> [Color] {
        let ambient = worldState.timeOfDay.ambientLight
        let base = layer == 0 ? 0.32 : 0.38

        let mainColor = Color(
            red: base * 0.75 * ambient,
            green: (base + 0.18) * ambient,
            blue: base * 0.65 * ambient
        )

        let fadeColor = Color(
            red: base * 0.7 * ambient,
            green: (base + 0.15) * ambient,
            blue: base * 0.6 * ambient
        ).opacity(0.0)

        return [mainColor, mainColor, fadeColor]
    }
}

struct SoftHill: View {
    let height: CGFloat
    let colors: [Color]
    let geometry: GeometryProxy

    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: -10, y: size.height))

            // Smooth rolling hill with bezier curves
            let hillTop = size.height * (1 - height)

            path.addLine(to: CGPoint(x: -10, y: hillTop + size.height * 0.08))
            path.addQuadCurve(
                to: CGPoint(x: size.width * 0.35, y: hillTop),
                control: CGPoint(x: size.width * 0.15, y: hillTop - 10)
            )
            path.addQuadCurve(
                to: CGPoint(x: size.width * 0.7, y: hillTop + 15),
                control: CGPoint(x: size.width * 0.52, y: hillTop - 5)
            )
            path.addQuadCurve(
                to: CGPoint(x: size.width + 10, y: hillTop + size.height * 0.05),
                control: CGPoint(x: size.width * 0.88, y: hillTop + 5)
            )

            path.addLine(to: CGPoint(x: size.width + 10, y: size.height))
            path.closeSubpath()

            // Gradient fill for soft top edge
            let gradient = Gradient(colors: colors)
            context.fill(
                path,
                with: .linearGradient(
                    gradient,
                    startPoint: CGPoint(x: size.width / 2, y: hillTop - 20),
                    endPoint: CGPoint(x: size.width / 2, y: hillTop + size.height * 0.15)
                )
            )
        }
    }
}

// MARK: - Ground Layer with Undulation and Texture

struct GroundLayer: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var worldWidth: CGFloat = 0

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Base ground with gentle undulation
            Canvas { context, size in
                // Draw undulating ground surface
                var groundPath = Path()
                groundPath.move(to: CGPoint(x: 0, y: size.height))

                // Start from bottom left - ground takes up more screen
                let groundTop = size.height * 0.52

                // Create gentle rolling hills on the ground
                groundPath.addLine(to: CGPoint(x: 0, y: groundTop + 8))

                // Undulating surface with subtle hills
                for x in stride(from: 0, through: effectiveWidth, by: 30) {
                    let hillVariation = sin(x / 120) * 8 + cos(x / 80) * 4
                    let y = groundTop + hillVariation
                    groundPath.addLine(to: CGPoint(x: x, y: y))
                }

                groundPath.addLine(to: CGPoint(x: effectiveWidth, y: size.height))
                groundPath.closeSubpath()

                // Main ground fill with gradient
                let groundGradient = Gradient(colors: [
                    Color(red: 0.35 * ambient, green: 0.45 * ambient, blue: 0.24 * ambient),
                    Color(red: 0.30 * ambient, green: 0.40 * ambient, blue: 0.20 * ambient),
                    Color(red: 0.25 * ambient, green: 0.32 * ambient, blue: 0.16 * ambient)
                ])

                context.fill(
                    groundPath,
                    with: .linearGradient(
                        groundGradient,
                        startPoint: CGPoint(x: 0, y: groundTop - 20),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                // Draw color variation patches on ground
                for i in 0..<Int(effectiveWidth / 60) {
                    let patchX = CGFloat(i) * 60 + CGFloat((i * 37) % 30)
                    let patchY = groundTop + 30 + CGFloat((i * 23) % 40)
                    let patchW = CGFloat(40 + (i * 17) % 30)
                    let patchH = CGFloat(20 + (i * 13) % 15)

                    let patchPath = Ellipse().path(in: CGRect(x: patchX, y: patchY, width: patchW, height: patchH))

                    // Alternate between darker and lighter patches
                    if i % 3 == 0 {
                        context.fill(patchPath, with: .color(Color.black.opacity(0.06)))
                    } else if i % 3 == 1 {
                        context.fill(patchPath, with: .color(Color.white.opacity(0.03)))
                    } else {
                        context.fill(patchPath, with: .color(Color(red: 0.28 * ambient, green: 0.35 * ambient, blue: 0.18 * ambient).opacity(0.4)))
                    }
                }

                // Add subtle texture dots
                for i in 0..<Int(effectiveWidth / 8) {
                    let x = CGFloat((i * 53 + 11) % Int(effectiveWidth))
                    let y = groundTop + 15 + CGFloat((i * 37 + 7) % Int(size.height - groundTop - 20))
                    let dotSize = CGFloat(1 + (i % 3))

                    context.opacity = 0.05
                    context.fill(
                        Circle().path(in: CGRect(x: x, y: y, width: dotSize, height: dotSize)),
                        with: .color(Color.black)
                    )
                }
            }
            .frame(width: effectiveWidth, height: geometry.size.height)
        }
    }
}

// MARK: - Enhanced Grass Layer

struct EnhancedGrassLayer: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var worldWidth: CGFloat = 0

    var density: Int {
        // Scale density with world width
        let baseCount = 30 + worldState.currentMilestone.id * 5
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        VStack {
            Spacer()

            ZStack {
                // Single refined grass layer
                GrassRow(
                    count: density,
                    heightRange: 18...35,
                    yOffset: 0,
                    geometry: geometry,
                    worldState: worldState,
                    worldWidth: worldWidth
                )
            }
            .frame(height: 50)
        }
    }
}

struct GrassRow: View {
    let count: Int
    let heightRange: ClosedRange<CGFloat>
    let yOffset: CGFloat
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var body: some View {
        Canvas { context, size in
            let ambient = worldState.timeOfDay.ambientLight
            let effectiveWidth = worldWidth > 0 ? worldWidth : size.width

            for i in 0..<count {
                // Distribute grass across full world width
                let x = CGFloat(i) * (effectiveWidth / CGFloat(count))
                let height = heightRange.lowerBound + CGFloat((i * 11) % Int(heightRange.upperBound - heightRange.lowerBound))
                let baseY = size.height - 5 + yOffset

                let swayOffset = sin(Double(i) * 0.4) * 2

                var path = Path()
                path.move(to: CGPoint(x: x, y: baseY))
                path.addQuadCurve(
                    to: CGPoint(x: x + CGFloat(swayOffset), y: baseY - height),
                    control: CGPoint(x: x + CGFloat(swayOffset) * 0.6, y: baseY - height * 0.6)
                )

                let grassColor = Color(
                    red: 0.22 * ambient + Double((i * 7) % 10) / 150,
                    green: 0.42 * ambient + Double((i * 11) % 10) / 120,
                    blue: 0.15 * ambient
                )

                context.stroke(path, with: .color(grassColor), lineWidth: 1.5)
            }
        }
    }
}

// MARK: - Distant Tree Layer (Background depth zone)

struct DistantTreeLayer: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    let parallaxOffset: CGFloat
    var worldWidth: CGFloat = 0

    var treeCount: Int {
        let baseCount = 8
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<treeCount, id: \.self) { index in
            DistantTree(index: index, worldState: worldState)
                .position(
                    x: distantTreeX(for: index, width: effectiveWidth) + parallaxOffset,
                    y: geometry.size.height * (0.34 + Double((index * 5) % 6) / 100.0)
                )
        }
    }

    func distantTreeX(for index: Int, width: CGFloat) -> CGFloat {
        let spacing = width / CGFloat(treeCount + 1)
        let variation = CGFloat((index * 41) % 40) - 20
        return spacing * CGFloat(index + 1) + variation
    }
}

struct DistantTree: View {
    let index: Int
    let worldState: WorldState

    var body: some View {
        let size: CGFloat = CGFloat(18 + (index * 5) % 14)
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Soft shadow (faded for distance)
            Ellipse()
                .fill(Color.black.opacity(0.10))
                .frame(width: size * 0.7, height: size * 0.15)
                .offset(x: -size * 0.08, y: size * 0.48)
                .blur(radius: 2)

            VStack(spacing: 0) {
                // Soft tree top - muted colors for distance
                ZStack {
                    // Shadow side
                    Ellipse()
                        .fill(Color(
                            red: 0.20 * ambient,
                            green: 0.34 * ambient,
                            blue: 0.18 * ambient
                        ))
                        .frame(width: size, height: size * 0.78)
                        .offset(x: -size * 0.05)

                    // Highlight side
                    Ellipse()
                        .fill(Color(
                            red: 0.26 * ambient,
                            green: 0.42 * ambient,
                            blue: 0.22 * ambient
                        ))
                        .frame(width: size * 0.7, height: size * 0.55)
                        .offset(x: size * 0.08, y: -size * 0.06)
                }
                .blur(radius: 1)

                Rectangle()
                    .fill(Color(red: 0.30 * ambient, green: 0.22 * ambient, blue: 0.14 * ambient))
                    .frame(width: size * 0.10, height: size * 0.22)
            }
        }
        // Atmospheric fade for distance
        .opacity(0.45)
    }
}

// MARK: - Tree Layer with Shadows

struct TreeLayer: View {
    let count: Int
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<count, id: \.self) { index in
            // Create depth variation - some trees closer (larger), some further (smaller)
            let depthFactor = 0.7 + Double((index * 17) % 6) / 10.0 // 0.7 to 1.2
            let baseSize = CGFloat(45 + (index * 13) % 35)
            let adjustedSize = baseSize * CGFloat(depthFactor)

            // Y position varies with depth - all trees grounded on the meadow (not floating)
            let yBase = 0.52 + (1.0 - depthFactor) * 0.06 + Double((index * 11) % 5) / 100.0

            RefinedTreeView(
                size: adjustedSize,
                index: index,
                worldState: worldState,
                depthFactor: depthFactor
            )
            .position(
                x: treeX(for: index, width: effectiveWidth),
                y: geometry.size.height * yBase
            )
        }
    }

    func treeX(for index: Int, width: CGFloat) -> CGFloat {
        // Distribute trees with clustering and gaps
        let baseSpacing = width / CGFloat(count + 1)
        let variation = CGFloat((index * 37) % 50) - 25
        let clusterOffset = sin(Double(index) * 1.3) * 30
        return baseSpacing * CGFloat(index + 1) + variation + CGFloat(clusterOffset)
    }
}

struct RefinedTreeView: View {
    let size: CGFloat
    let index: Int
    let worldState: WorldState
    var depthFactor: Double = 1.0
    @State private var sway: CGFloat = 0

    // Tree variety based on index
    var treeType: Int { index % 3 } // 0 = oak, 1 = birch, 2 = fruit

    var body: some View {
        let ambient = worldState.timeOfDay.ambientLight
        // Light comes from top-right, so shadows offset to bottom-left
        let shadowOffsetX: CGFloat = -size * 0.15
        let shadowOffsetY: CGFloat = size * 0.6

        ZStack {
            // Ground shadow - elongated, offset to bottom-left (light from top-right)
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.black.opacity(0.25),
                            Color.black.opacity(0.12),
                            Color.black.opacity(0)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.45
                    )
                )
                .frame(width: size * 0.9, height: size * 0.18)
                .offset(x: shadowOffsetX, y: shadowOffsetY)
                .blur(radius: 4)

            VStack(spacing: 0) {
                // Tree foliage - varies by tree type
                ZStack {
                    switch treeType {
                    case 1: // Birch tree - lighter, more vertical
                        // Back layer
                        Ellipse()
                            .fill(Color(red: 0.22 * ambient, green: 0.38 * ambient, blue: 0.18 * ambient))
                            .frame(width: size * 0.7, height: size * 0.85)
                            .offset(x: sway * 0.2 - size * 0.03, y: size * 0.05)

                        // Mid layer
                        Ellipse()
                            .fill(Color(red: 0.32 * ambient, green: 0.50 * ambient, blue: 0.28 * ambient))
                            .frame(width: size * 0.58, height: size * 0.72)
                            .offset(x: sway * 0.4, y: 0)

                        // Highlight
                        Ellipse()
                            .fill(Color(red: 0.42 * ambient, green: 0.62 * ambient, blue: 0.38 * ambient))
                            .frame(width: size * 0.4, height: size * 0.5)
                            .offset(x: size * 0.08, y: -size * 0.12)
                            .blur(radius: 1)

                    case 2: // Fruit tree - rounder, with fruit dots
                        // Back layer
                        Ellipse()
                            .fill(Color(red: 0.18 * ambient, green: 0.32 * ambient, blue: 0.15 * ambient))
                            .frame(width: size * 0.95, height: size * 0.75)
                            .offset(x: sway * 0.2 - size * 0.05, y: size * 0.06)

                        // Mid layer
                        Ellipse()
                            .fill(Color(red: 0.25 * ambient, green: 0.45 * ambient, blue: 0.22 * ambient))
                            .frame(width: size * 0.82, height: size * 0.62)
                            .offset(x: sway * 0.3, y: 0)

                        // Highlight
                        Ellipse()
                            .fill(Color(red: 0.35 * ambient, green: 0.58 * ambient, blue: 0.32 * ambient))
                            .frame(width: size * 0.55, height: size * 0.45)
                            .offset(x: size * 0.1, y: -size * 0.08)

                        // Fruit (apples/oranges)
                        FruitDotsView(size: size, index: index)

                    default: // Oak tree (original)
                        // Back layer (shadow side - darker, left)
                        Ellipse()
                            .fill(Color(red: 0.15 * ambient, green: 0.28 * ambient, blue: 0.12 * ambient))
                            .frame(width: size * 0.9, height: size * 0.72)
                            .offset(x: sway * 0.2 - size * 0.05, y: size * 0.08)

                        // Mid layer
                        Ellipse()
                            .fill(Color(red: 0.22 * ambient, green: 0.40 * ambient, blue: 0.18 * ambient))
                            .frame(width: size * 0.78, height: size * 0.60)
                            .offset(x: sway * 0.4, y: size * 0.02)

                        // Front/highlight layer (right side catches light)
                        Ellipse()
                            .fill(Color(red: 0.32 * ambient, green: 0.55 * ambient, blue: 0.28 * ambient))
                            .frame(width: size * 0.55, height: size * 0.42)
                            .offset(x: sway * 0.6 + size * 0.08, y: -size * 0.08)

                        // Top highlight (catches sunlight from top-right)
                        Ellipse()
                            .fill(Color(red: 0.38 * ambient, green: 0.62 * ambient, blue: 0.32 * ambient))
                            .frame(width: size * 0.35, height: size * 0.28)
                            .offset(x: size * 0.12, y: -size * 0.15)
                            .blur(radius: 1)
                    }
                }
                .frame(width: size, height: size * 0.75)

                // Trunk with shadow - varies by tree type
                ZStack {
                    if treeType == 1 { // Birch - white bark with marks
                        // Trunk shadow
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.6 * ambient, green: 0.58 * ambient, blue: 0.55 * ambient))
                            .frame(width: size * 0.12, height: size * 0.42)
                            .offset(x: -size * 0.02)

                        // Trunk main (white birch)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.92 * ambient, green: 0.90 * ambient, blue: 0.85 * ambient))
                            .frame(width: size * 0.10, height: size * 0.40)

                        // Birch marks
                        ForEach(0..<3, id: \.self) { markIndex in
                            RoundedRectangle(cornerRadius: 1)
                                .fill(Color.black.opacity(0.25))
                                .frame(width: size * 0.06, height: 2)
                                .offset(y: CGFloat(markIndex - 1) * size * 0.12)
                        }
                    } else {
                        // Standard trunk
                        // Trunk shadow (left side darker)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.25 * ambient, green: 0.16 * ambient, blue: 0.08 * ambient))
                            .frame(width: size * 0.16, height: size * 0.38)
                            .offset(x: -size * 0.02)

                        // Trunk main
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.40 * ambient, green: 0.28 * ambient, blue: 0.16 * ambient))
                            .frame(width: size * 0.14, height: size * 0.35)

                        // Trunk highlight (right side)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 0.48 * ambient, green: 0.35 * ambient, blue: 0.22 * ambient))
                            .frame(width: size * 0.06, height: size * 0.32)
                            .offset(x: size * 0.03)
                    }
                }
            }
        }
        // Fade distant trees slightly for atmospheric perspective
        .opacity(0.7 + depthFactor * 0.3)
        .onAppear {
            withAnimation(
                .easeInOut(duration: 4 + Double(index) * 0.8)
                .repeatForever(autoreverses: true)
            ) {
                sway = 3
            }
        }
    }
}

struct FruitDotsView: View {
    let size: CGFloat
    let index: Int

    var fruitColor: Color {
        // Alternate between red apples and orange fruits
        index % 2 == 0
            ? Color(red: 0.9, green: 0.2, blue: 0.15)
            : Color(red: 1.0, green: 0.6, blue: 0.1)
    }

    var body: some View {
        // Small fruit dots scattered on the foliage
        ForEach(0..<5, id: \.self) { fruitIndex in
            Circle()
                .fill(fruitColor)
                .frame(width: size * 0.08, height: size * 0.08)
                .offset(
                    x: CGFloat([-0.2, 0.15, -0.1, 0.25, 0][fruitIndex]) * size,
                    y: CGFloat([-0.1, 0.05, 0.15, -0.05, 0.1][fruitIndex]) * size
                )
        }
    }
}

// MARK: - Flower Clusters (Natural Groupings)

struct FlowerClusterLayer: View {
    let clusterCount: Int
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<clusterCount, id: \.self) { clusterIndex in
            FlowerCluster(
                clusterIndex: clusterIndex,
                geometry: geometry,
                worldState: worldState,
                worldWidth: effectiveWidth
            )
        }
    }
}

struct FlowerCluster: View {
    let clusterIndex: Int
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    // Distribute clusters across world width
    var clusterPosition: CGPoint {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width
        let screenWidth = geometry.size.width

        // Spread flowers evenly across world
        let spacing = effectiveWidth / CGFloat(max(1, 12))
        var xBase = spacing * CGFloat(clusterIndex % 12) + spacing / 2

        // Add variation - adjusted for higher ground level
        let xVariation = CGFloat((clusterIndex * 47) % 60) - 30
        var finalX = xBase + xVariation

        // Avoid dog's area (dog is at x: 0.22 of screen width, roughly 0.15-0.35 zone)
        let dogZoneStart = screenWidth * 0.12
        let dogZoneEnd = screenWidth * 0.38
        if finalX > dogZoneStart && finalX < dogZoneEnd {
            // Push flower to the right of dog zone
            finalX = dogZoneEnd + CGFloat((clusterIndex * 23) % 40)
        }

        // Avoid campfire area (campfire is at about 1.3x screen width)
        let campfireX = screenWidth * 1.3
        let campfireZoneStart = campfireX - 80
        let campfireZoneEnd = campfireX + 80
        if finalX > campfireZoneStart && finalX < campfireZoneEnd {
            finalX = campfireZoneEnd + CGFloat((clusterIndex * 19) % 30)
        }

        let yVariations: [CGFloat] = [0.56, 0.60, 0.58, 0.62, 0.57, 0.61, 0.59, 0.63, 0.55, 0.60, 0.58, 0.62]

        return CGPoint(
            x: finalX,
            y: geometry.size.height * yVariations[clusterIndex % yVariations.count]
        )
    }

    var body: some View {
        // 2-3 flowers per cluster
        let flowerCount = 2 + (clusterIndex % 2)

        ZStack {
            ForEach(0..<flowerCount, id: \.self) { flowerIndex in
                DelicateFlower(
                    color: flowerColor(for: clusterIndex + flowerIndex),
                    size: CGFloat(10 + (flowerIndex * 3) % 6), // Varying sizes
                    index: clusterIndex * 10 + flowerIndex
                )
                .offset(
                    x: CGFloat([-8, 6, 0][flowerIndex % 3]),
                    y: CGFloat([0, 3, -4][flowerIndex % 3])
                )
            }
        }
        .position(clusterPosition)
    }

    func flowerColor(for index: Int) -> Color {
        let colors: [Color] = [
            Color(red: 1.0, green: 0.75, blue: 0.8),   // Soft pink
            Color(red: 1.0, green: 0.92, blue: 0.7),   // Cream
            Color(red: 0.85, green: 0.78, blue: 1.0),  // Lavender
            Color(red: 1.0, green: 0.85, blue: 0.75),  // Peach
            Color(red: 0.8, green: 0.9, blue: 1.0),    // Soft blue
        ]
        return colors[index % colors.count]
    }
}

// MARK: - Bush/Shrub Layer (fills empty space between trees)

struct BushLayer: View {
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var bushCount: Int {
        let baseCount = 8 + worldState.currentMilestone.id * 2
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<bushCount, id: \.self) { index in
            BushView(
                index: index,
                worldState: worldState,
                size: CGFloat(25 + (index * 11) % 20)
            )
            .position(
                x: bushX(for: index, width: effectiveWidth),
                y: geometry.size.height * bushY(for: index)
            )
        }
    }

    func bushX(for index: Int, width: CGFloat) -> CGFloat {
        let spacing = width / CGFloat(bushCount + 1)
        let variation = CGFloat((index * 43) % 50) - 25
        return spacing * CGFloat(index + 1) + variation
    }

    func bushY(for index: Int) -> CGFloat {
        // Place bushes at ground level with slight variation (adjusted for higher ground)
        let baseY: [CGFloat] = [0.52, 0.55, 0.50, 0.53, 0.51, 0.56, 0.49, 0.54]
        return baseY[index % baseY.count]
    }
}

struct BushView: View {
    let index: Int
    let worldState: WorldState
    let size: CGFloat

    var body: some View {
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Shadow (offset to bottom-left for top-right light)
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.black.opacity(0.20),
                            Color.black.opacity(0.08),
                            Color.black.opacity(0)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.5
                    )
                )
                .frame(width: size * 1.1, height: size * 0.25)
                .offset(x: -size * 0.1, y: size * 0.38)
                .blur(radius: 3)

            // Bush body - multiple overlapping ellipses
            ZStack {
                // Back/shadow side (left, darker)
                Ellipse()
                    .fill(Color(red: 0.18 * ambient, green: 0.32 * ambient, blue: 0.15 * ambient))
                    .frame(width: size * 0.9, height: size * 0.65)
                    .offset(x: -size * 0.08, y: size * 0.05)

                // Middle layer
                Ellipse()
                    .fill(Color(red: 0.24 * ambient, green: 0.42 * ambient, blue: 0.20 * ambient))
                    .frame(width: size * 0.85, height: size * 0.58)

                // Front/highlight (right, lighter)
                Ellipse()
                    .fill(Color(red: 0.32 * ambient, green: 0.52 * ambient, blue: 0.26 * ambient))
                    .frame(width: size * 0.6, height: size * 0.45)
                    .offset(x: size * 0.1, y: -size * 0.05)

                // Top highlight
                Ellipse()
                    .fill(Color(red: 0.36 * ambient, green: 0.58 * ambient, blue: 0.30 * ambient))
                    .frame(width: size * 0.4, height: size * 0.3)
                    .offset(x: size * 0.08, y: -size * 0.12)
                    .blur(radius: 1)
            }
        }
    }
}

// MARK: - Rock/Stone Layer

struct RockLayer: View {
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var rockCount: Int {
        let baseCount = 6 + worldState.currentMilestone.id
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<rockCount, id: \.self) { index in
            RockView(
                index: index,
                worldState: worldState,
                size: CGFloat(12 + (index * 7) % 18)
            )
            .position(
                x: rockX(for: index, width: effectiveWidth),
                y: geometry.size.height * rockY(for: index)
            )
        }
    }

    func rockX(for index: Int, width: CGFloat) -> CGFloat {
        let spacing = width / CGFloat(rockCount + 1)
        let variation = CGFloat((index * 67) % 80) - 40
        return spacing * CGFloat(index + 1) + variation
    }

    func rockY(for index: Int) -> CGFloat {
        // Adjusted for higher ground level
        let baseY: [CGFloat] = [0.58, 0.56, 0.60, 0.57, 0.59, 0.55]
        return baseY[index % baseY.count]
    }
}

struct RockView: View {
    let index: Int
    let worldState: WorldState
    let size: CGFloat

    var body: some View {
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Shadow
            Ellipse()
                .fill(Color.black.opacity(0.18))
                .frame(width: size * 1.2, height: size * 0.3)
                .offset(x: -size * 0.12, y: size * 0.35)
                .blur(radius: 2)

            // Rock body - irregular shape with lighting
            ZStack {
                // Base rock (shadow side)
                RoundedRectangle(cornerRadius: size * 0.3)
                    .fill(Color(red: 0.35 * ambient, green: 0.33 * ambient, blue: 0.30 * ambient))
                    .frame(width: size, height: size * 0.7)
                    .rotationEffect(.degrees(Double((index * 23) % 20) - 10))

                // Highlight (top-right)
                RoundedRectangle(cornerRadius: size * 0.25)
                    .fill(Color(red: 0.50 * ambient, green: 0.48 * ambient, blue: 0.45 * ambient))
                    .frame(width: size * 0.6, height: size * 0.45)
                    .offset(x: size * 0.1, y: -size * 0.08)
                    .rotationEffect(.degrees(Double((index * 17) % 15) - 7))

                // Small detail
                Ellipse()
                    .fill(Color(red: 0.28 * ambient, green: 0.26 * ambient, blue: 0.24 * ambient))
                    .frame(width: size * 0.25, height: size * 0.18)
                    .offset(x: -size * 0.15, y: size * 0.1)
            }
        }
    }
}

// MARK: - Tall Grass Patches (fills gaps)

struct TallGrassPatchLayer: View {
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var patchCount: Int {
        let baseCount = 12 + worldState.currentMilestone.id * 2
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<patchCount, id: \.self) { index in
            TallGrassPatch(
                index: index,
                worldState: worldState,
                bladeCount: 5 + (index % 4)
            )
            .position(
                x: patchX(for: index, width: effectiveWidth),
                y: geometry.size.height * patchY(for: index)
            )
        }
    }

    func patchX(for index: Int, width: CGFloat) -> CGFloat {
        let spacing = width / CGFloat(patchCount + 1)
        let variation = CGFloat((index * 53) % 60) - 30
        return spacing * CGFloat(index + 1) + variation
    }

    func patchY(for index: Int) -> CGFloat {
        // Adjusted for higher ground level
        let baseY: [CGFloat] = [0.54, 0.56, 0.53, 0.57, 0.52, 0.55, 0.54, 0.58]
        return baseY[index % baseY.count]
    }
}

struct TallGrassPatch: View {
    let index: Int
    let worldState: WorldState
    let bladeCount: Int
    @State private var sway: Double = 0

    var body: some View {
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Subtle shadow for the patch
            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(width: CGFloat(bladeCount * 6), height: 6)
                .offset(y: 12)
                .blur(radius: 2)

            // Grass blades
            HStack(spacing: 2) {
                ForEach(0..<bladeCount, id: \.self) { bladeIndex in
                    GrassBlade(
                        height: CGFloat(18 + (bladeIndex * 7) % 12),
                        ambient: ambient,
                        sway: sway,
                        bladeIndex: bladeIndex
                    )
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.5 + Double(index % 3) * 0.5).repeatForever(autoreverses: true)) {
                sway = 1
            }
        }
    }
}

struct GrassBlade: View {
    let height: CGFloat
    let ambient: Double
    let sway: Double
    let bladeIndex: Int

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 1.5, y: height))
            path.addQuadCurve(
                to: CGPoint(x: 1.5 + sway * 3, y: 0),
                control: CGPoint(x: 1.5 + sway * 2, y: height * 0.4)
            )
        }
        .stroke(
            Color(red: 0.25 * ambient, green: 0.45 * ambient, blue: 0.20 * ambient),
            lineWidth: 2
        )
        .frame(width: 6, height: height)
    }
}

struct DelicateFlower: View {
    let color: Color
    let size: CGFloat
    let index: Int
    @State private var sway: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // Petals - smaller and more delicate
                ForEach(0..<5, id: \.self) { petalIndex in
                    Ellipse()
                        .fill(color.opacity(0.9))
                        .frame(width: size * 0.45, height: size * 0.7)
                        .offset(y: -size * 0.35)
                        .rotationEffect(.degrees(Double(petalIndex) * 72))
                }

                // Center
                Circle()
                    .fill(Color(red: 1.0, green: 0.9, blue: 0.5))
                    .frame(width: size * 0.35, height: size * 0.35)
            }
            .frame(width: size, height: size)

            // Thin stem
            Rectangle()
                .fill(Color(red: 0.3, green: 0.5, blue: 0.28))
                .frame(width: 1.5, height: size * 1.2)
        }
        .rotationEffect(.degrees(sway), anchor: .bottom)
        .onAppear {
            withAnimation(
                .easeInOut(duration: 3 + Double(index % 3) * 0.5)
                .repeatForever(autoreverses: true)
            ) {
                sway = Double([-2, 2, -1.5, 1.5][index % 4])
            }
        }
    }
}

// MARK: - Butterfly Layer

struct ButterflyLayer: View {
    let count: Int
    let geometry: GeometryProxy

    var body: some View {
        ForEach(0..<count, id: \.self) { index in
            AnimatedButterfly(index: index, geometry: geometry)
        }
    }
}

struct AnimatedButterfly: View {
    let index: Int
    let geometry: GeometryProxy

    @State private var position: CGPoint = .zero
    @State private var wingFlap: CGFloat = 1

    var body: some View {
        ButterflyShape(wingScale: wingFlap, colorIndex: index)
            .frame(width: 14, height: 10)
            .position(position)
            .onAppear {
                position = CGPoint(
                    x: CGFloat(80 + (index * 120) % Int(geometry.size.width - 160)),
                    y: geometry.size.height * 0.4 + CGFloat((index * 50) % 60)
                )

                withAnimation(.easeInOut(duration: 0.15).repeatForever(autoreverses: true)) {
                    wingFlap = 0.25
                }

                startFloating()
            }
    }

    func startFloating() {
        let duration = 6.0 + Double(index) * 2.0

        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            position = CGPoint(
                x: position.x + CGFloat([-50, 50, -35][index % 3]),
                y: position.y + CGFloat([25, -25, 18][index % 3])
            )
        }
    }
}

struct ButterflyShape: View {
    let wingScale: CGFloat
    let colorIndex: Int

    var color: Color {
        let colors: [Color] = [
            Color(red: 1.0, green: 0.75, blue: 0.85),
            Color(red: 0.85, green: 0.78, blue: 1.0),
            Color(red: 1.0, green: 0.88, blue: 0.65),
        ]
        return colors[colorIndex % colors.count]
    }

    var body: some View {
        HStack(spacing: 0.5) {
            Ellipse()
                .fill(color.opacity(0.85))
                .frame(width: 5, height: 8)
                .scaleEffect(y: wingScale)

            Capsule()
                .fill(Color.black.opacity(0.6))
                .frame(width: 2, height: 6)

            Ellipse()
                .fill(color.opacity(0.85))
                .frame(width: 5, height: 8)
                .scaleEffect(y: wingScale)
        }
    }
}

// MARK: - Bird Layer

struct BirdLayer: View {
    let geometry: GeometryProxy

    var body: some View {
        ForEach(0..<2, id: \.self) { index in
            FlyingBird(index: index, geometry: geometry)
        }
    }
}

struct FlyingBird: View {
    let index: Int
    let geometry: GeometryProxy

    @State private var xOffset: CGFloat = 0
    @State private var wingAngle: Double = 0

    var body: some View {
        BirdShape(wingAngle: wingAngle)
            .fill(Color.black.opacity(0.5))
            .frame(width: 16, height: 6)
            .position(
                x: -40 + xOffset,
                y: geometry.size.height * CGFloat(0.12 + Double(index) * 0.06)
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true)) {
                    wingAngle = 25
                }

                withAnimation(
                    .linear(duration: Double(18 + index * 6))
                    .repeatForever(autoreverses: false)
                ) {
                    xOffset = geometry.size.width + 80
                }
            }
    }
}

struct BirdShape: Shape {
    var wingAngle: Double

    var animatableData: Double {
        get { wingAngle }
        set { wingAngle = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()

        let center = CGPoint(x: rect.midX, y: rect.midY)

        // Simple V shape bird
        let wingY = CGFloat(sin(wingAngle * .pi / 180)) * 4

        path.move(to: CGPoint(x: center.x - 6, y: center.y - wingY))
        path.addQuadCurve(
            to: CGPoint(x: center.x, y: center.y),
            control: CGPoint(x: center.x - 3, y: center.y - wingY * 0.3)
        )
        path.addQuadCurve(
            to: CGPoint(x: center.x + 6, y: center.y - wingY),
            control: CGPoint(x: center.x + 3, y: center.y - wingY * 0.3)
        )

        return path
    }
}

// MARK: - Particle System

struct ParticleSystem: View {
    let geometry: GeometryProxy
    let timeOfDay: TimeOfDay

    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { index in
                FloatingParticle(index: index, geometry: geometry, timeOfDay: timeOfDay)
            }
        }
    }
}

struct FloatingParticle: View {
    let index: Int
    let geometry: GeometryProxy
    let timeOfDay: TimeOfDay

    @State private var position: CGPoint = .zero
    @State private var opacity: Double = 0

    var body: some View {
        Circle()
            .fill(particleColor)
            .frame(width: CGFloat(1.5 + Double(index % 2) * 0.5))
            .position(position)
            .opacity(opacity)
            .onAppear {
                position = CGPoint(
                    x: CGFloat((index * 67) % Int(geometry.size.width)),
                    y: CGFloat((index * 47) % Int(geometry.size.height * 0.5)) + geometry.size.height * 0.3
                )

                withAnimation(
                    .easeInOut(duration: Double(3 + index % 2))
                    .repeatForever(autoreverses: true)
                ) {
                    opacity = 0.5
                }

                withAnimation(
                    .easeInOut(duration: Double(10 + index % 4))
                    .repeatForever(autoreverses: true)
                ) {
                    position.y -= 40
                    position.x += CGFloat([-15, 15, -10, 10][index % 4])
                }
            }
    }

    var particleColor: Color {
        switch timeOfDay {
        case .sunset, .dawn:
            return Color(red: 1.0, green: 0.92, blue: 0.75)
        case .night:
            return Color.white.opacity(0.4)
        default:
            return Color(red: 1.0, green: 1.0, blue: 0.85)
        }
    }
}

// MARK: - Stats Card (Polished Design)

struct StepCounterCard: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var onMilestonesTap: (() -> Void)? = nil

    private let DC = DesignConstants.self

    var body: some View {
        VStack {
            Spacer()

            VStack(spacing: DC.spacing12) {
                // Main stats row
                HStack(spacing: DC.spacing16) {
                    // Progress ring with today's steps
                    DailyProgressRing(stats: worldState.stats)

                    // Stats column
                    VStack(alignment: .leading, spacing: 6) {
                        // Streak
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 12))
                                .foregroundColor(DC.Colors.accent)
                            Text("\(worldState.stats.currentStreak) day streak")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.9))
                        }

                        // Yesterday comparison
                        HStack(spacing: 4) {
                            Image(systemName: worldState.stats.vsYesterday >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(worldState.stats.vsYesterday >= 0 ? DC.Colors.success : .white.opacity(0.5))
                            Text(worldState.stats.vsYesterdayText)
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.white.opacity(0.6))
                        }

                        // Steps to goal
                        if !worldState.stats.hitDailyGoal {
                            Text("\(formatNumber(worldState.stats.stepsToGoal)) to goal")
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.white.opacity(0.5))
                        } else {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(DC.Colors.success)
                                Text("Goal reached!")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(DC.Colors.success)
                            }
                        }
                    }

                    Spacer()
                }

                // Divider
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 1)
                    .padding(.horizontal, DC.spacing8)

                // Milestone progress row
                MilestoneProgressRow(worldState: worldState, onTap: onMilestonesTap)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, DC.spacing16)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: DC.radiusLarge)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: DC.radiusLarge)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.12),
                                    Color.white.opacity(0.04)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    RoundedRectangle(cornerRadius: DC.radiusLarge)
                        .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                }
            )
            .shadow(color: Color.black.opacity(0.2), radius: 24, x: 0, y: 10)
            .padding(.horizontal, DC.spacing24)
            .padding(.bottom, 88)
        }
    }

    private func formatNumber(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}

// MARK: - Daily Progress Ring

struct DailyProgressRing: View {
    let stats: UserStats
    private let ringSize: CGFloat = 80
    private let lineWidth: CGFloat = 7

    var body: some View {
        ZStack {
            // Background ring
            Circle()
                .stroke(Color.white.opacity(0.15), lineWidth: lineWidth)

            // Progress ring
            Circle()
                .trim(from: 0, to: min(stats.dailyProgress, 1.0))
                .stroke(
                    AngularGradient(
                        colors: [
                            DesignConstants.Colors.success,
                            DesignConstants.Colors.secondary,
                            DesignConstants.Colors.success
                        ],
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            // Overflow indicator (if over 100%)
            if stats.dailyProgress > 1.0 {
                Circle()
                    .trim(from: 0, to: min(stats.dailyProgress - 1.0, 1.0))
                    .stroke(
                        DesignConstants.Colors.accent,
                        style: StrokeStyle(lineWidth: lineWidth - 2, lineCap: .round)
                    )
                    .padding(2)
                    .rotationEffect(.degrees(-90))
            }

            // Center content
            VStack(spacing: 2) {
                Text(formatStepsShort(stats.todaySteps))
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)

                Text("today")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .frame(width: ringSize, height: ringSize)
    }

    private func formatStepsShort(_ steps: Int) -> String {
        if steps >= 10000 {
            return String(format: "%.1fK", Double(steps) / 1000.0)
        } else if steps >= 1000 {
            return String(format: "%.1fK", Double(steps) / 1000.0)
        }
        return "\(steps)"
    }
}

// MARK: - Milestone Progress Row

struct MilestoneProgressRow: View {
    let worldState: WorldState
    var onTap: (() -> Void)? = nil

    var body: some View {
        Button(action: { onTap?() }) {
            HStack(spacing: DesignConstants.spacing12) {
                // Current milestone icon
                ZStack {
                    Circle()
                        .fill(DesignConstants.Colors.primary.opacity(0.3))
                        .frame(width: 36, height: 36)

                    Image(systemName: worldState.currentMilestone.icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                }

                // Progress info
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(worldState.currentMilestone.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)

                        if let next = worldState.nextMilestone {
                            Text("→")
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.4))
                            Text(next.name)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }

                    // Mini progress bar
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                                .frame(height: 4)

                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            DesignConstants.Colors.success,
                                            DesignConstants.Colors.secondary
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * worldState.progressToNextMilestone, height: 4)
                        }
                    }
                    .frame(height: 4)
                }

                Spacer()

                // Steps to next
                if worldState.nextMilestone != nil {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(formatStepsCompact(worldState.stepsToNextMilestone))
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.9))
                        Text("to go")
                            .font(.system(size: 10, weight: .regular))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }

                // Chevron
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func formatStepsCompact(_ steps: Int) -> String {
        if steps >= 1000 {
            return String(format: "%.1fK", Double(steps) / 1000.0)
        }
        return "\(steps)"
    }
}

// MARK: - Pond View (75K milestone)

struct PondView: View {
    let worldState: WorldState
    let geometry: GeometryProxy
    var worldWidth: CGFloat = 0

    @State private var ripple: Double = 0

    // Position pond in the expanded world area
    var pondX: CGFloat {
        let basePosition = geometry.size.width * 0.85
        return min(basePosition, worldWidth > 0 ? worldWidth * 0.28 : basePosition)
    }

    var body: some View {
        let ambient = worldState.timeOfDay.ambientLight

        ZStack {
            // Pond shadow/depth
            Ellipse()
                .fill(Color.black.opacity(0.2))
                .frame(width: 120, height: 50)
                .offset(y: 2)
                .blur(radius: 3)

            // Main pond body
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.3 * ambient, green: 0.5 * ambient, blue: 0.65 * ambient),
                            Color(red: 0.2 * ambient, green: 0.35 * ambient, blue: 0.5 * ambient),
                            Color(red: 0.15 * ambient, green: 0.25 * ambient, blue: 0.4 * ambient)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 60
                    )
                )
                .frame(width: 110, height: 45)

            // Water reflection/shine
            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.25),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 80, height: 30)
                .offset(x: -10, y: -5)

            // Ripple effect
            Ellipse()
                .stroke(Color.white.opacity(0.15 - ripple * 0.1), lineWidth: 1)
                .frame(width: 30 + ripple * 40, height: 12 + ripple * 16)
                .opacity(1 - ripple)

            // Lily pads
            LilyPad(size: 18, rotation: -15)
                .offset(x: -35, y: 5)

            LilyPad(size: 22, rotation: 25)
                .offset(x: 25, y: -8)

            LilyPad(size: 16, rotation: -40)
                .offset(x: 40, y: 12)

            // Lily flower
            LilyFlower(size: 10)
                .offset(x: 28, y: -12)

            // Small cattails/reeds on edge
            CattailCluster()
                .offset(x: -55, y: -10)
        }
        .position(x: pondX, y: geometry.size.height * 0.54)
        .onAppear {
            scheduleRipple()
        }
    }

    func scheduleRipple() {
        withAnimation(.easeOut(duration: 2)) {
            ripple = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            ripple = 0
            scheduleRipple()
        }
    }
}

struct LilyPad: View {
    let size: CGFloat
    let rotation: Double

    var body: some View {
        ZStack {
            // Main pad
            Circle()
                .fill(Color(red: 0.25, green: 0.5, blue: 0.3))
                .frame(width: size, height: size)

            // Notch cut-out (pie slice)
            PieSlice(startAngle: .degrees(-20), endAngle: .degrees(20))
                .fill(Color(red: 0.2, green: 0.35, blue: 0.5)) // Water color
                .frame(width: size, height: size)

            // Vein lines
            Path { path in
                path.move(to: CGPoint(x: size/2, y: size/2))
                path.addLine(to: CGPoint(x: size * 0.2, y: size * 0.3))
            }
            .stroke(Color(red: 0.18, green: 0.38, blue: 0.22), lineWidth: 0.5)

            Path { path in
                path.move(to: CGPoint(x: size/2, y: size/2))
                path.addLine(to: CGPoint(x: size * 0.3, y: size * 0.75))
            }
            .stroke(Color(red: 0.18, green: 0.38, blue: 0.22), lineWidth: 0.5)
        }
        .rotationEffect(.degrees(rotation))
    }
}

struct PieSlice: Shape {
    let startAngle: Angle
    let endAngle: Angle

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: center)
        path.addArc(center: center, radius: rect.width/2, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.closeSubpath()
        return path
    }
}

struct LilyFlower: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            // Petals
            ForEach(0..<6, id: \.self) { i in
                Ellipse()
                    .fill(Color(red: 1.0, green: 0.95, blue: 0.95))
                    .frame(width: size * 0.5, height: size * 0.9)
                    .offset(y: -size * 0.35)
                    .rotationEffect(.degrees(Double(i) * 60))
            }

            // Center
            Circle()
                .fill(Color(red: 1.0, green: 0.9, blue: 0.5))
                .frame(width: size * 0.4, height: size * 0.4)
        }
    }
}

struct CattailCluster: View {
    var body: some View {
        HStack(spacing: 3) {
            CattailStalk(height: 28)
            CattailStalk(height: 35)
            CattailStalk(height: 30)
        }
    }
}

struct CattailStalk: View {
    let height: CGFloat
    @State private var sway: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            // Brown cattail head
            Capsule()
                .fill(Color(red: 0.4, green: 0.28, blue: 0.18))
                .frame(width: 4, height: 10)

            // Green stalk
            Rectangle()
                .fill(Color(red: 0.3, green: 0.45, blue: 0.28))
                .frame(width: 2, height: height)
        }
        .rotationEffect(.degrees(sway), anchor: .bottom)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) {
                sway = Double.random(in: -3...3)
            }
        }
    }
}

// MARK: - Varied Flower Types

struct TulipLayer: View {
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var tulipCount: Int {
        let baseCount = 6
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<tulipCount, id: \.self) { index in
            TulipView(index: index, worldState: worldState)
                .position(
                    x: tulipX(for: index, width: effectiveWidth),
                    y: geometry.size.height * tulipY(for: index)
                )
        }
    }

    func tulipX(for index: Int, width: CGFloat) -> CGFloat {
        let screenWidth = geometry.size.width
        let spacing = width / CGFloat(tulipCount + 1)
        let variation = CGFloat((index * 61) % 50) - 25
        var x = spacing * CGFloat(index + 1) + variation

        // Avoid dog's area (dog is at x: 0.22 of screen width)
        let dogZoneStart = screenWidth * 0.12
        let dogZoneEnd = screenWidth * 0.38
        if x > dogZoneStart && x < dogZoneEnd {
            x = dogZoneEnd + CGFloat((index * 31) % 50)
        }

        // Avoid campfire area (campfire is at about 1.3x screen width)
        let campfireX = screenWidth * 1.3
        let campfireZoneStart = campfireX - 80
        let campfireZoneEnd = campfireX + 80
        if x > campfireZoneStart && x < campfireZoneEnd {
            x = campfireZoneEnd + CGFloat((index * 23) % 35)
        }

        return x
    }

    func tulipY(for index: Int) -> CGFloat {
        let baseY: [CGFloat] = [0.58, 0.60, 0.57, 0.61, 0.59, 0.56]
        return baseY[index % baseY.count]
    }
}

struct TulipView: View {
    let index: Int
    let worldState: WorldState
    @State private var sway: Double = 0

    var tulipColor: Color {
        let colors: [Color] = [
            Color(red: 1.0, green: 0.3, blue: 0.35),  // Red
            Color(red: 1.0, green: 0.6, blue: 0.7),   // Pink
            Color(red: 1.0, green: 0.85, blue: 0.3),  // Yellow
            Color(red: 0.95, green: 0.5, blue: 0.2),  // Orange
            Color(red: 0.7, green: 0.3, blue: 0.6),   // Purple
        ]
        return colors[index % colors.count]
    }

    var body: some View {
        VStack(spacing: 0) {
            // Tulip head (cup shape)
            ZStack {
                // Back petals
                Ellipse()
                    .fill(tulipColor.opacity(0.8))
                    .frame(width: 10, height: 14)
                    .offset(y: 2)

                // Front petal
                Ellipse()
                    .fill(tulipColor)
                    .frame(width: 12, height: 16)

                // Highlight
                Ellipse()
                    .fill(Color.white.opacity(0.3))
                    .frame(width: 5, height: 8)
                    .offset(x: 2, y: -3)
            }

            // Stem
            Rectangle()
                .fill(Color(red: 0.25, green: 0.45, blue: 0.22))
                .frame(width: 2, height: 20)

            // Leaf
            Ellipse()
                .fill(Color(red: 0.28, green: 0.5, blue: 0.25))
                .frame(width: 5, height: 12)
                .rotationEffect(.degrees(25))
                .offset(x: 4, y: -8)
        }
        .rotationEffect(.degrees(sway), anchor: .bottom)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.5 + Double(index % 3) * 0.3).repeatForever(autoreverses: true)) {
                sway = Double([-2, 2, -1.5][index % 3])
            }
        }
    }
}

struct DaisyLayer: View {
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var daisyCount: Int {
        let baseCount = 8
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<daisyCount, id: \.self) { index in
            DaisyView(index: index, worldState: worldState)
                .position(
                    x: daisyX(for: index, width: effectiveWidth),
                    y: geometry.size.height * daisyY(for: index)
                )
        }
    }

    func daisyX(for index: Int, width: CGFloat) -> CGFloat {
        let screenWidth = geometry.size.width
        let spacing = width / CGFloat(daisyCount + 1)
        let variation = CGFloat((index * 73) % 60) - 30
        var x = spacing * CGFloat(index + 1) + variation

        // Avoid dog's area (dog is at x: 0.22 of screen width)
        let dogZoneStart = screenWidth * 0.12
        let dogZoneEnd = screenWidth * 0.38
        if x > dogZoneStart && x < dogZoneEnd {
            x = dogZoneEnd + CGFloat((index * 41) % 60)
        }

        // Avoid campfire area (campfire is at about 1.3x screen width)
        let campfireX = screenWidth * 1.3
        let campfireZoneStart = campfireX - 80
        let campfireZoneEnd = campfireX + 80
        if x > campfireZoneStart && x < campfireZoneEnd {
            x = campfireZoneEnd + CGFloat((index * 29) % 40)
        }

        return x
    }

    func daisyY(for index: Int) -> CGFloat {
        let baseY: [CGFloat] = [0.59, 0.61, 0.58, 0.62, 0.57, 0.60, 0.63, 0.56]
        return baseY[index % baseY.count]
    }
}

struct DaisyView: View {
    let index: Int
    let worldState: WorldState
    @State private var sway: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            // Daisy head
            ZStack {
                // White petals
                ForEach(0..<10, id: \.self) { petalIndex in
                    Ellipse()
                        .fill(Color.white)
                        .frame(width: 4, height: 9)
                        .offset(y: -5)
                        .rotationEffect(.degrees(Double(petalIndex) * 36))
                }

                // Yellow center
                Circle()
                    .fill(Color(red: 1.0, green: 0.85, blue: 0.2))
                    .frame(width: 6, height: 6)
            }
            .frame(width: 18, height: 18)

            // Stem
            Rectangle()
                .fill(Color(red: 0.28, green: 0.48, blue: 0.24))
                .frame(width: 1.5, height: 18)
        }
        .rotationEffect(.degrees(sway), anchor: .bottom)
        .onAppear {
            withAnimation(.easeInOut(duration: 3 + Double(index % 3) * 0.4).repeatForever(autoreverses: true)) {
                sway = Double([-1.5, 1.5, -1, 1][index % 4])
            }
        }
    }
}

struct SunflowerLayer: View {
    let geometry: GeometryProxy
    let worldState: WorldState
    var worldWidth: CGFloat = 0

    var sunflowerCount: Int {
        let baseCount = 4
        let widthMultiplier = max(1, Int((worldWidth > 0 ? worldWidth : geometry.size.width) / geometry.size.width))
        return baseCount * widthMultiplier
    }

    var body: some View {
        let effectiveWidth = worldWidth > 0 ? worldWidth : geometry.size.width

        ForEach(0..<sunflowerCount, id: \.self) { index in
            SunflowerView(index: index, worldState: worldState)
                .position(
                    x: sunflowerX(for: index, width: effectiveWidth),
                    y: geometry.size.height * sunflowerY(for: index)
                )
        }
    }

    func sunflowerX(for index: Int, width: CGFloat) -> CGFloat {
        let screenWidth = geometry.size.width
        let spacing = width / CGFloat(sunflowerCount + 1)
        let variation = CGFloat((index * 89) % 80) - 40
        var x = spacing * CGFloat(index + 1) + variation

        // Avoid dog's area (dog is at x: 0.22 of screen width)
        let dogZoneStart = screenWidth * 0.12
        let dogZoneEnd = screenWidth * 0.38
        if x > dogZoneStart && x < dogZoneEnd {
            x = dogZoneEnd + CGFloat((index * 53) % 70)
        }

        // Avoid campfire area (campfire is at about 1.3x screen width)
        let campfireX = screenWidth * 1.3
        let campfireZoneStart = campfireX - 80
        let campfireZoneEnd = campfireX + 80
        if x > campfireZoneStart && x < campfireZoneEnd {
            x = campfireZoneEnd + CGFloat((index * 37) % 50)
        }

        return x
    }

    func sunflowerY(for index: Int) -> CGFloat {
        // Sunflowers are tall, so position them lower (trunk at ground level)
        let baseY: [CGFloat] = [0.52, 0.54, 0.51, 0.53]
        return baseY[index % baseY.count]
    }
}

struct SunflowerView: View {
    let index: Int
    let worldState: WorldState
    @State private var sway: Double = 0

    let ambient: Double = 1.0

    var body: some View {
        VStack(spacing: 0) {
            // Sunflower head
            ZStack {
                // Outer yellow petals
                ForEach(0..<14, id: \.self) { petalIndex in
                    Ellipse()
                        .fill(Color(red: 1.0, green: 0.82, blue: 0.1))
                        .frame(width: 8, height: 18)
                        .offset(y: -12)
                        .rotationEffect(.degrees(Double(petalIndex) * 25.7))
                }

                // Inner petals
                ForEach(0..<10, id: \.self) { petalIndex in
                    Ellipse()
                        .fill(Color(red: 1.0, green: 0.75, blue: 0.0))
                        .frame(width: 6, height: 12)
                        .offset(y: -8)
                        .rotationEffect(.degrees(Double(petalIndex) * 36 + 18))
                }

                // Brown center with seeds pattern
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.35, green: 0.22, blue: 0.1),
                                Color(red: 0.45, green: 0.3, blue: 0.15)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 12
                        )
                    )
                    .frame(width: 20, height: 20)

                // Seed pattern (dots)
                ForEach(0..<8, id: \.self) { dotIndex in
                    Circle()
                        .fill(Color(red: 0.25, green: 0.15, blue: 0.05))
                        .frame(width: 2, height: 2)
                        .offset(y: -5)
                        .rotationEffect(.degrees(Double(dotIndex) * 45))
                }
            }
            .frame(width: 45, height: 45)

            // Thick stem
            Rectangle()
                .fill(Color(red: 0.3, green: 0.5, blue: 0.25))
                .frame(width: 4, height: 50)

            // Large leaves
            HStack(spacing: 0) {
                Ellipse()
                    .fill(Color(red: 0.32, green: 0.52, blue: 0.28))
                    .frame(width: 12, height: 22)
                    .rotationEffect(.degrees(-35))
                    .offset(x: -8, y: -30)

                Ellipse()
                    .fill(Color(red: 0.28, green: 0.48, blue: 0.24))
                    .frame(width: 12, height: 22)
                    .rotationEffect(.degrees(35))
                    .offset(x: 8, y: -40)
            }
        }
        .rotationEffect(.degrees(sway), anchor: .bottom)
        .onAppear {
            withAnimation(.easeInOut(duration: 4 + Double(index % 2)).repeatForever(autoreverses: true)) {
                sway = Double([-1.5, 1.5][index % 2])
            }
        }
    }
}

// MARK: - Previews

#Preview("Fresh Start - 0 steps") {
    MeadowView(worldState: WorldState(totalSteps: 0, todaySteps: 0))
}

#Preview("Growing - 5K steps") {
    MeadowView(worldState: WorldState(totalSteps: 5_000, todaySteps: 2_500))
}

#Preview("Thriving - 10K steps") {
    MeadowView(worldState: WorldState(totalSteps: 10_000, todaySteps: 4_200))
}

#Preview("Flourishing - 25K steps") {
    MeadowView(worldState: WorldState(totalSteps: 25_000, todaySteps: 8_000))
}

#Preview("Companion - 50K (Dog)") {
    MeadowView(worldState: WorldState(totalSteps: 50_000, todaySteps: 12_000))
}

#Preview("Sanctuary - 100K (Campfire)") {
    MeadowView(worldState: WorldState(totalSteps: 100_000, todaySteps: 10_000))
}

#Preview("Homestead - 500K (Cabin)") {
    MeadowView(worldState: WorldState(totalSteps: 500_000, todaySteps: 15_000))
}

#Preview("Legendary - 1M (Aurora)") {
    MeadowView(worldState: WorldState(totalSteps: 1_000_000, todaySteps: 20_000))
}
