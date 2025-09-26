//
//  OnboardingView.swift (HIG-Improved)
//  BitGuard
//
//  Apple HIG-compliant onboarding with enhanced UX patterns.
//

import SwiftUI

public struct OnboardingView: View {
    @State private var currentPage = 0
    @State private var showingCreateWallet = false
    @State private var showingImportWallet = false
    @State private var hasCompletedOnboarding = false

    private let pages = OnboardingPage.allCases

    public var body: some View {
        ZStack {
            // Adaptive background with subtle gradient
            backgroundGradient
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress and skip
                headerSection

                // Page content with enhanced animations
                TabView(selection: $currentPage) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                        OnboardingPageView(page: page, index: index, currentIndex: currentPage)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: currentPage)

                // Navigation with improved button styles
                navigationSection
            }
        }
        .sheet(isPresented: $showingCreateWallet) {
            CreateWalletOnboardingView()
        }
        .sheet(isPresented: $showingImportWallet) {
            ImportWalletView()
        }
        .onAppear {
            // Start any intro animations
            setupInitialAnimations()
        }
    }

    // MARK: - Background

    private var backgroundGradient: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: BitGuardColors.primaryBlue.opacity(0.03), location: 0.0),
                .init(color: BitGuardColors.backgroundPrimary, location: 0.3),
                .init(color: BitGuardColors.backgroundPrimary, location: 0.7),
                .init(color: BitGuardColors.secondaryBlue.opacity(0.03), location: 1.0)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Header Section

    private var headerSection: some View {
        HStack {
            // Progress indicators
            HStack(spacing: BitGuardSpacing.xs) {
                ForEach(0..<pages.count, id: \.self) { index in
                    Circle()
                        .fill(index == currentPage ? BitGuardColors.primaryBlue : BitGuardColors.fillTertiary)
                        .frame(width: 8, height: 8)
                        .scaleEffect(index == currentPage ? 1.2 : 1.0)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: currentPage)
                }
            }

            Spacer()

            // Skip button (hidden on last page)
            if currentPage < pages.count - 1 {
                Button("Skip") {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                        currentPage = pages.count - 1
                    }
                }
                .font(BitGuardTypography.subheadline)
                .foregroundColor(BitGuardColors.labelSecondary)
                .accessibilityHint("Skip to the end of onboarding")
            }
        }
        .padding(.horizontal, BitGuardSpacing.screenPadding)
        .padding(.top, BitGuardSpacing.sm)
    }

    // MARK: - Navigation Section

    private var navigationSection: some View {
        VStack(spacing: BitGuardSpacing.lg) {
            if currentPage == pages.count - 1 {
                // Final page - action buttons
                actionButtons
            } else {
                // Navigation controls
                navigationControls
            }
        }
        .padding(.horizontal, BitGuardSpacing.screenPadding)
        .padding(.bottom, BitGuardSpacing.xl)
    }

    private var actionButtons: some View {
        VStack(spacing: BitGuardSpacing.md) {
            Button("Create New Wallet") {
                showingCreateWallet = true
            }
            .buttonStyle(BitGuardComponentStyles.PrimaryButton())
            .accessibilityHint("Start creating a new secure wallet")

            Button("Import Existing Wallet") {
                showingImportWallet = true
            }
            .buttonStyle(BitGuardComponentStyles.SecondaryButton())
            .accessibilityHint("Restore a wallet from backup or passkey")
        }
    }

    private var navigationControls: some View {
        HStack {
            // Back button (hidden on first page)
            if currentPage > 0 {
                Button("Back") {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                        currentPage = max(currentPage - 1, 0)
                    }
                }
                .font(BitGuardTypography.subheadline)
                .foregroundColor(BitGuardColors.labelSecondary)
            } else {
                // Spacer to maintain layout
                Text("")
            }

            Spacer()

            // Next button
            Button("Next") {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    currentPage = min(currentPage + 1, pages.count - 1)
                }
            }
            .buttonStyle(BitGuardComponentStyles.CompactButton())
            .accessibilityHint("Continue to next page")
        }
    }

    // MARK: - Setup

    private func setupInitialAnimations() {
        // Any initial setup animations would go here
    }
}

// MARK: - Onboarding Page View

private struct OnboardingPageView: View {
    let page: OnboardingPage
    let index: Int
    let currentIndex: Int

    @State private var hasAppeared = false
    @State private var animateContent = false

    var body: some View {
        ScrollView {
            VStack(spacing: BitGuardSpacing.sectionLarge) {
                Spacer(minLength: BitGuardSpacing.xl)

                // Illustration with enhanced animations
                illustrationSection

                // Content section
                contentSection

                // Features section
                if !page.features.isEmpty {
                    featuresSection
                }

                Spacer()
            }
            .padding(.horizontal, BitGuardSpacing.screenPadding)
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.1)) {
                hasAppeared = true
            }
            withAnimation(.spring(response: 1.0, dampingFraction: 0.8).delay(0.3)) {
                animateContent = true
            }
        }
        .onChange(of: currentIndex) { newIndex in
            // Reset animations when page changes
            if newIndex != index {
                hasAppeared = false
                animateContent = false
            } else {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    hasAppeared = true
                }
                withAnimation(.spring(response: 0.8, dampingFraction: 0.8).delay(0.2)) {
                    animateContent = true
                }
            }
        }
    }

    // MARK: - Illustration Section

    private var illustrationSection: some View {
        ZStack {
            // Background circle for visual interest
            Circle()
                .fill(page.accentColor.opacity(0.1))
                .frame(width: 140, height: 140)
                .scaleEffect(hasAppeared ? 1.0 : 0.8)
                .opacity(hasAppeared ? 1.0 : 0.0)

            // Main icon
            Image(systemName: page.systemImage)
                .font(.system(size: 64, weight: .light))
                .foregroundColor(page.accentColor)
                .symbolRenderingMode(.hierarchical)
                .scaleEffect(hasAppeared ? 1.0 : 0.3)
                .opacity(hasAppeared ? 1.0 : 0.0)
                .symbolEffect(.pulse.byLayer, isActive: currentIndex == index)
        }
        .accessibilityHidden(true) // Decorative element
    }

    // MARK: - Content Section

    private var contentSection: some View {
        VStack(spacing: BitGuardSpacing.lg) {
            Text(page.title)
                .font(BitGuardTypography.largeTitle)
                .foregroundColor(BitGuardColors.labelPrimary)
                .multilineTextAlignment(.center)
                .opacity(animateContent ? 1.0 : 0.0)
                .offset(y: animateContent ? 0 : 20)

            Text(page.description)
                .font(BitGuardTypography.body)
                .foregroundColor(BitGuardColors.labelSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .opacity(animateContent ? 1.0 : 0.0)
                .offset(y: animateContent ? 0 : 15)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Features Section

    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: BitGuardSpacing.md) {
            ForEach(Array(page.features.enumerated()), id: \.offset) { featureIndex, feature in
                EnhancedFeatureRow(
                    text: feature,
                    index: featureIndex,
                    isVisible: animateContent
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Enhanced Feature Row

private struct EnhancedFeatureRow: View {
    let text: String
    let index: Int
    let isVisible: Bool

    var body: some View {
        HStack(spacing: BitGuardSpacing.md) {
            // Check mark with animation
            Image(systemName: BitGuardSymbols.success)
                .font(BitGuardTypography.headline)
                .foregroundColor(BitGuardColors.successGreen)
                .symbolRenderingMode(.hierarchical)
                .scaleEffect(isVisible ? 1.0 : 0.5)
                .opacity(isVisible ? 1.0 : 0.0)
                .animation(
                    .spring(response: 0.6, dampingFraction: 0.7)
                        .delay(Double(index) * 0.1),
                    value: isVisible
                )

            Text(text)
                .font(BitGuardTypography.subheadline)
                .foregroundColor(BitGuardColors.labelPrimary)
                .multilineTextAlignment(.leading)
                .opacity(isVisible ? 1.0 : 0.0)
                .offset(x: isVisible ? 0 : -10)
                .animation(
                    .spring(response: 0.7, dampingFraction: 0.8)
                        .delay(Double(index) * 0.1 + 0.1),
                    value: isVisible
                )

            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Onboarding Pages (Enhanced)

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
            return "The most secure Bitcoin wallet designed for the modern world. Your keys, your Bitcoin, your control."
        case .security:
            return "Your Bitcoin is protected by Apple's Secure Enclave and cutting-edge cryptography that adapts to threats."
        case .multisig:
            return "Require multiple signatures to spend, eliminating single points of failure while maintaining usability."
        case .noSeedPhrase:
            return "Forget complicated seed phrases. Use biometrics, hardware keys, and modern recovery methods instead."
        case .getStarted:
            return "Choose how you'd like to begin your secure Bitcoin journey with BitGuard."
        }
    }

    var systemImage: String {
        switch self {
        case .welcome:
            return BitGuardSymbols.shieldFill
        case .security:
            return BitGuardSymbols.securityFill
        case .multisig:
            return "person.2.badge.key.fill"
        case .noSeedPhrase:
            return BitGuardSymbols.faceID
        case .getStarted:
            return "arrow.right.circle.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .welcome:
            return BitGuardColors.primaryBlue
        case .security:
            return BitGuardColors.successGreen
        case .multisig:
            return BitGuardColors.accentOrange
        case .noSeedPhrase:
            return Color.purple
        case .getStarted:
            return BitGuardColors.primaryBlue
        }
    }

    var features: [String] {
        switch self {
        case .welcome:
            return []
        case .security:
            return [
                "Hardware-backed key storage in Secure Enclave",
                "Biometric authentication with Face ID & Touch ID",
                "End-to-end encryption for all sensitive data"
            ]
        case .multisig:
            return [
                "2-of-3 or custom multi-signature configurations",
                "Seamless hardware wallet integration",
                "Professional guardian service backup options"
            ]
        case .noSeedPhrase:
            return [
                "Apple Passkey recovery with biometric security",
                "Hardware wallet backup for maximum security",
                "Professional custody options for institutions"
            ]
        case .getStarted:
            return []
        }
    }
}

// MARK: - Enhanced Create Wallet Flow

private struct CreateWalletOnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep = 0
    @State private var biometricsPassed = false
    @State private var hardwareConnected = false
    @State private var selectedConfig = WalletCreationConfig.standard
    @State private var animateProgress = false

    private let steps = ["Verify Identity", "Connect Hardware", "Choose Setup", "Create Wallet"]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Enhanced progress header
                EnhancedProgressHeader(
                    steps: steps,
                    currentStep: currentStep,
                    isAnimated: animateProgress
                )

                // Step content with smooth transitions
                TabView(selection: $currentStep) {
                    BiometricVerificationStep(
                        onSuccess: {
                            biometricsPassed = true
                            hapticFeedback(.success)
                        }
                    )
                    .tag(0)

                    HardwareConnectionStep(
                        onSuccess: {
                            hardwareConnected = true
                            hapticFeedback(.success)
                        }
                    )
                    .tag(1)

                    ConfigurationSelectionStep(
                        selectedConfig: $selectedConfig
                    )
                    .tag(2)

                    WalletCreationStep(
                        config: selectedConfig,
                        onComplete: {
                            hapticFeedback(.success)
                            dismiss()
                        }
                    )
                    .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: currentStep)

                // Enhanced navigation
                EnhancedNavigationBar(
                    currentStep: $currentStep,
                    totalSteps: steps.count,
                    canProceed: canProceedFromCurrentStep,
                    onCancel: { dismiss() }
                )
            }
            .navigationBarHidden(true)
            .onAppear {
                withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.2)) {
                    animateProgress = true
                }
            }
        }
    }

    private var canProceedFromCurrentStep: Bool {
        switch currentStep {
        case 0: return biometricsPassed
        case 1: return hardwareConnected
        case 2: return true
        case 3: return false
        default: return false
        }
    }

    private func hapticFeedback(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
}

// MARK: - Enhanced Progress Header

private struct EnhancedProgressHeader: View {
    let steps: [String]
    let currentStep: Int
    let isAnimated: Bool

    var body: some View {
        VStack(spacing: BitGuardSpacing.lg) {
            // Progress visualization
            HStack {
                ForEach(0..<steps.count, id: \.self) { index in
                    HStack {
                        // Step indicator
                        ZStack {
                            Circle()
                                .fill(stepBackgroundColor(for: index))
                                .frame(width: 24, height: 24)

                            if index < currentStep {
                                Image(systemName: BitGuardSymbols.success)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                            } else {
                                Text("\(index + 1)")
                                    .font(BitGuardTypography.caption1)
                                    .fontWeight(.semibold)
                                    .foregroundColor(stepTextColor(for: index))
                            }
                        }
                        .scaleEffect(isAnimated ? 1.0 : 0.8)
                        .animation(
                            .spring(response: 0.6, dampingFraction: 0.7)
                                .delay(Double(index) * 0.1),
                            value: isAnimated
                        )

                        // Connecting line
                        if index < steps.count - 1 {
                            Rectangle()
                                .fill(index < currentStep ? BitGuardColors.primaryBlue : BitGuardColors.fillTertiary)
                                .frame(height: 2)
                                .scaleEffect(x: isAnimated ? 1.0 : 0.3, anchor: .leading)
                                .animation(
                                    .spring(response: 0.8, dampingFraction: 0.8)
                                        .delay(Double(index) * 0.1 + 0.2),
                                    value: isAnimated
                                )
                        }
                    }
                }
            }
            .padding(.horizontal, BitGuardSpacing.screenPadding)

            // Current step title
            Text(steps[currentStep])
                .font(BitGuardTypography.title3)
                .fontWeight(.semibold)
                .foregroundColor(BitGuardColors.labelPrimary)
                .opacity(isAnimated ? 1.0 : 0.0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.5), value: isAnimated)
        }
        .padding(.vertical, BitGuardSpacing.lg)
        .background(BitGuardColors.backgroundSecondary)
    }

    private func stepBackgroundColor(for index: Int) -> Color {
        if index <= currentStep {
            return BitGuardColors.primaryBlue
        } else {
            return BitGuardColors.fillTertiary
        }
    }

    private func stepTextColor(for index: Int) -> Color {
        if index <= currentStep {
            return .white
        } else {
            return BitGuardColors.labelSecondary
        }
    }
}

// MARK: - Enhanced Navigation Bar

private struct EnhancedNavigationBar: View {
    @Binding var currentStep: Int
    let totalSteps: Int
    let canProceed: Bool
    let onCancel: () -> Void

    var body: some View {
        HStack {
            Button("Cancel") {
                onCancel()
            }
            .font(BitGuardTypography.subheadline)
            .foregroundColor(BitGuardColors.labelSecondary)

            Spacer()

            if currentStep < totalSteps - 1 {
                Button("Next") {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                        currentStep += 1
                    }
                }
                .buttonStyle(BitGuardComponentStyles.CompactButton())
                .disabled(!canProceed)
                .opacity(canProceed ? 1.0 : 0.6)
                .scaleEffect(canProceed ? 1.0 : 0.95)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: canProceed)
            }
        }
        .padding(BitGuardSpacing.screenPadding)
        .background(BitGuardColors.backgroundSecondary)
    }
}

// MARK: - Step Implementations (Enhanced versions of existing steps)

private struct BiometricVerificationStep: View {
    let onSuccess: () -> Void
    @State private var isVerifying = false
    @State private var isVerified = false
    @State private var animateIcon = false

    var body: some View {
        VStack(spacing: BitGuardSpacing.sectionLarge) {
            Spacer()

            VStack(spacing: BitGuardSpacing.xl) {
                // Animated icon
                ZStack {
                    Circle()
                        .fill(isVerified ? BitGuardColors.successGreen.opacity(0.1) : BitGuardColors.primaryBlue.opacity(0.1))
                        .frame(width: 120, height: 120)
                        .scaleEffect(animateIcon ? 1.0 : 0.8)

                    Image(systemName: isVerified ? BitGuardSymbols.success : BitGuardSymbols.faceID)
                        .font(.system(size: 48))
                        .foregroundColor(isVerified ? BitGuardColors.successGreen : BitGuardColors.primaryBlue)
                        .symbolRenderingMode(.hierarchical)
                        .scaleEffect(animateIcon ? 1.0 : 0.3)
                        .symbolEffect(.pulse.byLayer, isActive: isVerifying)
                }

                VStack(spacing: BitGuardSpacing.md) {
                    Text(isVerified ? "Verified!" : "Verify Your Identity")
                        .font(BitGuardTypography.title1)
                        .foregroundColor(BitGuardColors.labelPrimary)

                    Text(isVerified ? "Your identity has been successfully verified" : "Use Face ID or Touch ID to secure your wallet creation")
                        .font(BitGuardTypography.body)
                        .foregroundColor(BitGuardColors.labelSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BitGuardSpacing.lg)
                }
            }

            if !isVerified {
                Button("Verify with Biometrics") {
                    performBiometricVerification()
                }
                .buttonStyle(BitGuardComponentStyles.PrimaryButton())
                .disabled(isVerifying)
                .padding(.horizontal, BitGuardSpacing.screenPadding)
            }

            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.2)) {
                animateIcon = true
            }
        }
    }

    private func performBiometricVerification() {
        isVerifying = true

        // Simulate biometric verification with proper timing
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                isVerifying = false
                isVerified = true
            }
            onSuccess()
        }
    }
}

private struct HardwareConnectionStep: View {
    let onSuccess: () -> Void
    @State private var isConnecting = false
    @State private var isConnected = false
    @State private var animateIcon = false

    var body: some View {
        VStack(spacing: BitGuardSpacing.sectionLarge) {
            Spacer()

            VStack(spacing: BitGuardSpacing.xl) {
                // Animated hardware icon
                ZStack {
                    Circle()
                        .fill(isConnected ? BitGuardColors.successGreen.opacity(0.1) : BitGuardColors.primaryBlue.opacity(0.1))
                        .frame(width: 120, height: 120)
                        .scaleEffect(animateIcon ? 1.0 : 0.8)

                    Image(systemName: isConnected ? BitGuardSymbols.success : BitGuardSymbols.hardwareFill)
                        .font(.system(size: 48))
                        .foregroundColor(isConnected ? BitGuardColors.successGreen : BitGuardColors.primaryBlue)
                        .symbolRenderingMode(.hierarchical)
                        .scaleEffect(animateIcon ? 1.0 : 0.3)
                        .symbolEffect(.pulse.byLayer, isActive: isConnecting)
                }

                VStack(spacing: BitGuardSpacing.md) {
                    Text(isConnected ? "Hardware Connected" : "Connect Hardware Wallet")
                        .font(BitGuardTypography.title1)
                        .foregroundColor(BitGuardColors.labelPrimary)

                    Text(isConnected ? "Your hardware wallet is ready for secure signing" : "Connect your Ledger, Trezor, or other hardware wallet via Bluetooth or USB")
                        .font(BitGuardTypography.body)
                        .foregroundColor(BitGuardColors.labelSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BitGuardSpacing.lg)
                }
            }

            if !isConnected {
                VStack(spacing: BitGuardSpacing.md) {
                    Button("Connect Hardware Wallet") {
                        connectHardwareWallet()
                    }
                    .buttonStyle(BitGuardComponentStyles.PrimaryButton())
                    .disabled(isConnecting)

                    Button("Skip (Use Device Only)") {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                            isConnected = true
                        }
                        onSuccess()
                    }
                    .font(BitGuardTypography.subheadline)
                    .foregroundColor(BitGuardColors.labelSecondary)
                }
                .padding(.horizontal, BitGuardSpacing.screenPadding)
            }

            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.2)) {
                animateIcon = true
            }
        }
    }

    private func connectHardwareWallet() {
        isConnecting = true

        // Simulate hardware wallet connection
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                isConnecting = false
                isConnected = true
            }
            onSuccess()
        }
    }
}

// MARK: - Placeholder Components

private struct ConfigurationSelectionStep: View {
    @Binding var selectedConfig: WalletCreationConfig

    var body: some View {
        Text("Configuration selection with improved HIG styling")
            .font(BitGuardTypography.body)
            .foregroundColor(BitGuardColors.labelSecondary)
    }
}

private struct WalletCreationStep: View {
    let config: WalletCreationConfig
    let onComplete: () -> Void

    var body: some View {
        Text("Wallet creation with enhanced progress indicators")
            .font(BitGuardTypography.body)
            .foregroundColor(BitGuardColors.labelSecondary)
    }
}

private struct ImportWalletView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Text("Import wallet with improved HIG styling")
            .font(BitGuardTypography.body)
            .foregroundColor(BitGuardColors.labelSecondary)
            .navigationTitle("Import Wallet")
    }
}