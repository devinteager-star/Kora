import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void

    @State private var currentPage = 0
    @State private var isRequestingPermission = false

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [
                    Color(red: 0.53, green: 0.81, blue: 0.92),
                    Color(red: 0.94, green: 0.94, blue: 0.86)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 40) {
                Spacer()

                // Page content
                TabView(selection: $currentPage) {
                    WelcomePage()
                        .tag(0)

                    HowItWorksPage()
                        .tag(1)

                    PermissionPage(
                        isRequesting: $isRequestingPermission,
                        onRequestPermission: requestHealthKitPermission
                    )
                    .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 400)

                // Page indicators
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(index == currentPage ? Color.white : Color.white.opacity(0.4))
                            .frame(width: 8, height: 8)
                    }
                }

                Spacer()

                // Bottom button
                Button(action: handleButtonTap) {
                    Text(buttonText)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(Color(red: 0.3, green: 0.5, blue: 0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                }
                .disabled(isRequestingPermission)
                .opacity(isRequestingPermission ? 0.6 : 1)
                .padding(.horizontal, 40)
                .padding(.bottom, 50)
            }
        }
    }

    private var buttonText: String {
        switch currentPage {
        case 0, 1:
            return "Continue"
        case 2:
            return isRequestingPermission ? "Connecting..." : "Connect to Health"
        default:
            return "Continue"
        }
    }

    private func handleButtonTap() {
        if currentPage < 2 {
            withAnimation {
                currentPage += 1
            }
        } else {
            requestHealthKitPermission()
        }
    }

    private func requestHealthKitPermission() {
        isRequestingPermission = true

        Task {
            let healthService = HealthKitService()
            await healthService.requestAuthorization()

            await MainActor.run {
                isRequestingPermission = false
                onComplete()
            }
        }
    }
}

// MARK: - Welcome Page

struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 24) {
            // Simple meadow icon
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 120, height: 120)

                Image(systemName: "leaf.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.white)
            }

            VStack(spacing: 12) {
                Text("Welcome to Kora")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(.white)

                Text("A peaceful place that grows\nwith every step you take")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundColor(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
        }
        .padding(.horizontal, 40)
    }
}

// MARK: - How It Works Page

struct HowItWorksPage: View {
    var body: some View {
        VStack(spacing: 32) {
            VStack(spacing: 12) {
                Text("How it works")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(.white)

                Text("Simply walk. Your meadow evolves.")
                    .font(.system(size: 17))
                    .foregroundColor(.white.opacity(0.9))
            }

            VStack(alignment: .leading, spacing: 20) {
                FeatureRow(
                    icon: "figure.walk",
                    title: "Walk naturally",
                    description: "No tracking, no pressure"
                )

                FeatureRow(
                    icon: "sparkles",
                    title: "Watch it grow",
                    description: "Your world blooms over time"
                )

                FeatureRow(
                    icon: "heart.fill",
                    title: "Stay calm",
                    description: "No streaks, no competition"
                )
            }
            .padding(.horizontal, 20)
        }
        .padding(.horizontal, 40)
    }
}

struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.2))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.8))
            }

            Spacer()
        }
    }
}

// MARK: - Permission Page

struct PermissionPage: View {
    @Binding var isRequesting: Bool
    let onRequestPermission: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 120, height: 120)

                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.white)
            }

            VStack(spacing: 12) {
                Text("Connect to Health")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(.white)

                Text("Kora reads your step count to\ngrow your meadow. That's all.")
                    .font(.system(size: 17))
                    .foregroundColor(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)

                Text("We never store or share your data.")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal, 40)
    }
}

// MARK: - Preview

#Preview {
    OnboardingView(onComplete: {})
}
