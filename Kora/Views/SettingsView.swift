import SwiftUI

struct SettingsView: View {
    @ObservedObject var subscriptionService: SubscriptionService
    @Environment(\.dismiss) private var dismiss
    @State private var showPaywall = false

    var body: some View {
        NavigationView {
            List {
                // Subscription Section
                Section {
                    SubscriptionStatusRow(subscriptionService: subscriptionService)

                    if !subscriptionService.isSubscribed {
                        Button(action: { showPaywall = true }) {
                            HStack {
                                Label("Upgrade to Premium", systemImage: "sparkles")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    Button(action: restorePurchases) {
                        Label("Restore Purchases", systemImage: "arrow.clockwise")
                    }
                } header: {
                    Text("Subscription")
                }

                // About Section
                Section {
                    HStack {
                        Label("Version", systemImage: "info.circle")
                        Spacer()
                        Text(appVersion)
                            .foregroundColor(.secondary)
                    }

                    Link(destination: URL(string: "https://devinteager-star.github.io/Kora/privacy.html")!) {
                        HStack {
                            Label("Privacy Policy", systemImage: "hand.raised")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }

                    Link(destination: URL(string: "https://devinteager-star.github.io/Kora/terms.html")!) {
                        HStack {
                            Label("Terms of Service", systemImage: "doc.text")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Text("About")
                }

                // Support Section
                Section {
                    Link(destination: URL(string: "mailto:devinteager@gmail.com")!) {
                        HStack {
                            Label("Contact Support", systemImage: "envelope")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Text("Support")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView(subscriptionService: subscriptionService)
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func restorePurchases() {
        Task {
            await subscriptionService.storeKitService.restorePurchases()
            subscriptionService.checkSubscriptionState()
        }
    }
}

// MARK: - Subscription Status Row

struct SubscriptionStatusRow: View {
    @ObservedObject var subscriptionService: SubscriptionService

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Status")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text(statusText)
                    .font(.headline)
            }

            Spacer()

            statusIcon
        }
        .padding(.vertical, 4)
    }

    private var statusText: String {
        switch subscriptionService.subscriptionState {
        case .unknown:
            return "Loading..."
        case .trial(let days):
            return "Trial (\(days) day\(days == 1 ? "" : "s") left)"
        case .subscribed:
            return "Premium Active"
        case .expired:
            return "Trial Expired"
        }
    }

    private var statusIcon: some View {
        Group {
            switch subscriptionService.subscriptionState {
            case .unknown:
                ProgressView()
            case .trial:
                Image(systemName: "clock.fill")
                    .foregroundColor(.orange)
            case .subscribed:
                Image(systemName: "checkmark.seal.fill")
                    .foregroundColor(.green)
            case .expired:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)
            }
        }
        .font(.title2)
    }
}

#Preview {
    SettingsView(subscriptionService: SubscriptionService())
}
