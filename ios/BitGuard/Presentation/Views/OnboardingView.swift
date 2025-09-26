//
//  OnboardingView.swift
//  BitGuard
//
//  Onboarding flow for new users.
//

import SwiftUI

public struct OnboardingView: View {
    @State private var currentPage = 0
    @State private var showingCreateWallet = false
    @State private var showingImportWallet = false

    private let pages = OnboardingPage.allCases

    public var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [
                    Color.blue.opacity(0.1),
                    Color.purple.opacity(0.1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Page indicator
                pageIndicator
                    .padding(.top)

                // Page content
                TabView(selection: $currentPage) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        OnboardingPageView(page: page)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentPage)

                // Navigation buttons
                navigationButtons
            }
        }
        .sheet(isPresented: $showingCreateWallet) {
            CreateWalletOnboardingView()
        }
        .sheet(isPresented: $showingImportWallet) {
            ImportWalletView()
        }
    }

    // MARK: - Page Indicator

    private var pageIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<pages.count, id: \.self) { index in
                Circle()
                    .fill(index == currentPage ? Color.blue : Color.gray.opacity(0.3))
                    .frame(width: 8, height: 8)
                    .scaleEffect(index == currentPage ? 1.2 : 1.0)
                    .animation(.easeInOut(duration: 0.3), value: currentPage)
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Navigation Buttons

    private var navigationButtons: some View {
        VStack(spacing: 16) {
            if currentPage == pages.count - 1 {
                // Last page - show action buttons
                VStack(spacing: 12) {
                    Button("Create New Wallet") {
                        showingCreateWallet = true
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    Button("Import Existing Wallet") {
                        showingImportWallet = true
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            } else {
                // Other pages - show navigation buttons
                HStack {
                    Button("Skip") {
                        currentPage = pages.count - 1
                    }
                    .foregroundColor(.secondary)

                    Spacer()

                    Button("Next") {
                        withAnimation {
                            currentPage = min(currentPage + 1, pages.count - 1)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }
}

// MARK: - Onboarding Page View

private struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Illustration
            Image(systemName: page.systemImage)
                .font(.system(size: 80))
                .foregroundColor(page.accentColor)
                .padding(.bottom, 16)

            // Content
            VStack(spacing: 16) {
                Text(page.title)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text(page.description)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            // Features list (if applicable)
            if !page.features.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(page.features, id: \.self) { feature in
                        FeatureRow(text: feature)
                    }
                }
                .padding(.top, 16)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Feature Row

private struct FeatureRow: View {
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.headline)

            Text(text)
                .font(.subheadline)
                .multilineTextAlignment(.leading)

            Spacer()
        }
    }
}

// MARK: - Button Styles

private struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                LinearGradient(
                    colors: [.blue, .purple],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(12)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

private struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fontWeight(.medium)
            .foregroundColor(.blue)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.blue, lineWidth: 2)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Onboarding Pages

private enum OnboardingPage: CaseIterable {
    case welcome
    case security
    case multisig
    case noSeedPhrase
    case getStarted

    var title: String {
        switch self {
        case .welcome:
            return "Welcome to BitGuard"
        case .security:
            return "Bank-Level Security"
        case .multisig:
            return "Multi-Signature Protection"
        case .noSeedPhrase:
            return "No Seed Phrases"
        case .getStarted:
            return "Ready to Get Started?"
        }
    }

    var description: String {
        switch self {
        case .welcome:
            return "The most secure Bitcoin wallet designed for the modern world"
        case .security:
            return "Your Bitcoin is protected by Apple's Secure Enclave and cutting-edge cryptography"
        case .multisig:
            return "Require multiple signatures to spend, eliminating single points of failure"
        case .noSeedPhrase:
            return "Forget complicated seed phrases. Use biometrics and hardware keys instead"
        case .getStarted:
            return "Choose how you'd like to begin your journey with BitGuard"
        }
    }

    var systemImage: String {
        switch self {
        case .welcome:
            return "shield.lefthalf.fill"
        case .security:
            return "lock.shield.fill"
        case .multisig:
            return "person.2.badge.key.fill"
        case .noSeedPhrase:
            return "faceid"
        case .getStarted:
            return "arrow.right.circle.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .welcome:
            return .blue
        case .security:
            return .green
        case .multisig:
            return .orange
        case .noSeedPhrase:
            return .purple
        case .getStarted:
            return .blue
        }
    }

    var features: [String] {
        switch self {
        case .welcome:
            return []
        case .security:
            return [
                "Hardware-backed key storage",
                "Biometric authentication",
                "End-to-end encryption"
            ]
        case .multisig:
            return [
                "2-of-3 or custom configurations",
                "Hardware wallet integration",
                "Guardian service backup"
            ]
        case .noSeedPhrase:
            return [
                "Apple Passkey recovery",
                "Hardware wallet backup",
                "Professional custody options"
            ]
        case .getStarted:
            return []
        }
    }
}

// MARK: - Create Wallet Onboarding

private struct CreateWalletOnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep = 0
    @State private var hasPassedBiometrics = false
    @State private var hasConnectedHardware = false
    @State private var selectedConfig = WalletCreationConfig.standard

    private let steps = ["Verify Identity", "Connect Hardware", "Choose Setup", "Create Wallet"]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Progress header
                OnboardingProgressHeader(
                    steps: steps,
                    currentStep: currentStep
                )

                // Step content
                TabView(selection: $currentStep) {
                    BiometricVerificationStep(
                        onSuccess: { hasPassedBiometrics = true }
                    )
                    .tag(0)

                    HardwareConnectionStep(
                        onSuccess: { hasConnectedHardware = true }
                    )
                    .tag(1)

                    ConfigurationSelectionStep(
                        selectedConfig: $selectedConfig
                    )
                    .tag(2)

                    WalletCreationStep(
                        config: selectedConfig,
                        onComplete: { dismiss() }
                    )
                    .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Navigation
                OnboardingNavigationBar(
                    currentStep: $currentStep,
                    totalSteps: steps.count,
                    canProceed: canProceedFromCurrentStep,
                    onCancel: { dismiss() }
                )
            }
            .navigationBarHidden(true)
        }
    }

    private var canProceedFromCurrentStep: Bool {
        switch currentStep {
        case 0: return hasPassedBiometrics
        case 1: return hasConnectedHardware
        case 2: return true
        case 3: return false  // Final step
        default: return false
        }
    }
}

// MARK: - Onboarding Components

private struct OnboardingProgressHeader: View {
    let steps: [String]
    let currentStep: Int

    var body: some View {
        VStack(spacing: 16) {
            // Progress bar
            HStack {
                ForEach(0..<steps.count, id: \.self) { index in
                    HStack {
                        Circle()
                            .fill(index <= currentStep ? Color.blue : Color.gray.opacity(0.3))
                            .frame(width: 10, height: 10)

                        if index < steps.count - 1 {
                            Rectangle()
                                .fill(index < currentStep ? Color.blue : Color.gray.opacity(0.3))
                                .frame(height: 1)
                        }
                    }
                }
            }
            .padding(.horizontal)

            // Current step title
            Text(steps[currentStep])
                .font(.headline)
                .fontWeight(.semibold)
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}

private struct OnboardingNavigationBar: View {
    @Binding var currentStep: Int
    let totalSteps: Int
    let canProceed: Bool
    let onCancel: () -> Void

    var body: some View {
        HStack {
            Button("Cancel") {
                onCancel()
            }
            .foregroundColor(.secondary)

            Spacer()

            if currentStep < totalSteps - 1 {
                Button("Next") {
                    withAnimation {
                        currentStep += 1
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canProceed)
            }
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Onboarding Steps

private struct BiometricVerificationStep: View {
    let onSuccess: () -> Void
    @State private var isVerifying = false
    @State private var isVerified = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            VStack(spacing: 24) {
                Image(systemName: isVerified ? "checkmark.shield.fill" : "faceid")
                    .font(.system(size: 80))
                    .foregroundColor(isVerified ? .green : .blue)

                VStack(spacing: 12) {
                    Text(isVerified ? "Verified!" : "Verify Your Identity")
                        .font(.title)
                        .fontWeight(.bold)

                    Text(isVerified ? "Your identity has been verified" : "Use Face ID or Touch ID to secure your wallet")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }

            if !isVerified {
                Button("Verify with Biometrics") {
                    performBiometricVerification()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isVerifying)
            }

            Spacer()
        }
        .padding()
    }

    private func performBiometricVerification() {
        isVerifying = true

        // Simulate biometric verification
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            isVerifying = false
            isVerified = true
            onSuccess()
        }
    }
}

private struct HardwareConnectionStep: View {
    let onSuccess: () -> Void
    @State private var isConnecting = false
    @State private var isConnected = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            VStack(spacing: 24) {
                Image(systemName: isConnected ? "checkmark.circle.fill" : "externaldrive")
                    .font(.system(size: 80))
                    .foregroundColor(isConnected ? .green : .blue)

                VStack(spacing: 12) {
                    Text(isConnected ? "Hardware Connected" : "Connect Hardware Wallet")
                        .font(.title)
                        .fontWeight(.bold)

                    Text(isConnected ? "Your hardware wallet is ready" : "Connect your Ledger, Trezor, or other hardware wallet via Bluetooth or USB")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }

            if !isConnected {
                VStack(spacing: 12) {
                    Button("Connect Hardware Wallet") {
                        connectHardwareWallet()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isConnecting)

                    Button("Skip (Use Device Only)") {
                        isConnected = true
                        onSuccess()
                    }
                    .foregroundColor(.secondary)
                }
            }

            Spacer()
        }
        .padding()
    }

    private func connectHardwareWallet() {
        isConnecting = true

        // Simulate hardware wallet connection
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            isConnecting = false
            isConnected = true
            onSuccess()
        }
    }
}

private struct ConfigurationSelectionStep: View {
    @Binding var selectedConfig: WalletCreationConfig

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Text("Choose Your Setup")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("Select a configuration that matches your security needs")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top)

                ForEach(WalletPreset.allCases, id: \.self) { preset in
                    PresetSelectionCard(
                        preset: preset,
                        isSelected: selectedConfig.name == preset.config.name,
                        onSelect: { selectedConfig = preset.config }
                    )
                }
            }
            .padding()
        }
    }
}

private struct PresetSelectionCard: View {
    let preset: WalletPreset
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 16) {
                HStack {
                    Image(systemName: preset.icon)
                        .font(.title)
                        .foregroundColor(preset.color)
                        .frame(width: 44, height: 44)
                        .background(preset.color.opacity(0.1))
                        .cornerRadius(8)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.headline)
                            .foregroundColor(.primary)

                        Text(preset.description)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer()

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.blue)
                    }
                }
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct WalletCreationStep: View {
    let config: WalletCreationConfig
    let onComplete: () -> Void
    @State private var isCreating = false
    @State private var isComplete = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            VStack(spacing: 24) {
                if isComplete {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.green)

                    VStack(spacing: 12) {
                        Text("Wallet Created!")
                            .font(.title)
                            .fontWeight(.bold)

                        Text("Your secure wallet is ready to use")
                            .font(.body)
                            .foregroundColor(.secondary)
                    }

                    Button("Get Started") {
                        onComplete()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else if isCreating {
                    ProgressView()
                        .scaleEffect(1.5)

                    VStack(spacing: 12) {
                        Text("Creating Wallet...")
                            .font(.title)
                            .fontWeight(.bold)

                        Text("Setting up your secure multisig wallet")
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                } else {
                    Image(systemName: "wallet.pass.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.blue)

                    VStack(spacing: 12) {
                        Text("Ready to Create")
                            .font(.title)
                            .fontWeight(.bold)

                        Text("Your \(config.name) will be created with \(config.requiredSignatures) of \(config.totalCosigners) signature security")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    Button("Create Wallet") {
                        createWallet()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }

            Spacer()
        }
        .padding()
    }

    private func createWallet() {
        isCreating = true

        // Simulate wallet creation
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            isCreating = false
            isComplete = true
        }
    }
}

// MARK: - Import Wallet View

private struct ImportWalletView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 32) {
                Spacer()

                VStack(spacing: 24) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.blue)

                    VStack(spacing: 12) {
                        Text("Import Wallet")
                            .font(.title)
                            .fontWeight(.bold)

                        Text("Restore an existing BitGuard wallet or import from another source")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }

                VStack(spacing: 16) {
                    Button("Restore with Passkey") {
                        // Handle passkey recovery
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    Button("Import Hardware Wallet") {
                        // Handle hardware wallet import
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    Button("Import from Backup") {
                        // Handle backup import
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Import Wallet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}