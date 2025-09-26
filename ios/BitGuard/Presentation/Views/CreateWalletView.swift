//
//  CreateWalletView.swift
//  BitGuard
//
//  Wallet creation flow with configuration options.
//

import SwiftUI

public struct CreateWalletView: View {
    @ObservedObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var currentStep = 0
    @State private var walletName = ""
    @State private var selectedPreset: WalletPreset = .standard
    @State private var customConfig = WalletCreationConfig.standard
    @State private var showingCustomConfig = false
    @State private var isCreating = false
    @State private var showingError = false
    @State private var errorMessage = ""

    private let steps = ["Choose Type", "Configure", "Review", "Create"]

    public var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                progressHeader

                TabView(selection: $currentStep) {
                    presetSelectionStep
                        .tag(0)

                    configurationStep
                        .tag(1)

                    reviewStep
                        .tag(2)

                    creationStep
                        .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .disabled(isCreating)

                navigationButtons
            }
            .navigationTitle("Create Wallet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(isCreating)
                }
            }
            .alert("Creation Failed", isPresented: $showingError) {
                Button("OK") {
                    errorMessage = ""
                }
            } message: {
                Text(errorMessage)
            }
        }
    }

    // MARK: - Progress Header

    private var progressHeader: some View {
        VStack(spacing: 16) {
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

            Text(steps[currentStep])
                .font(.headline)
                .fontWeight(.semibold)
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Step 1: Preset Selection

    private var presetSelectionStep: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                Text("Choose a wallet type that fits your security needs")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                ForEach(WalletPreset.allCases, id: \.self) { preset in
                    PresetCard(
                        preset: preset,
                        isSelected: selectedPreset == preset
                    ) {
                        selectedPreset = preset
                        customConfig = preset.config
                        walletName = preset.config.name
                    }
                }

                CustomConfigCard(
                    isSelected: showingCustomConfig
                ) {
                    showingCustomConfig = true
                    selectedPreset = .standard // Default
                }
            }
            .padding()
        }
    }

    // MARK: - Step 2: Configuration

    private var configurationStep: some View {
        Form {
            Section("Wallet Details") {
                TextField("Wallet Name", text: $walletName)
                    .textFieldStyle(.roundedBorder)

                Picker("Network", selection: $customConfig.network) {
                    ForEach(BitcoinNetwork.allCases, id: \.self) { network in
                        Text(network.displayName)
                            .tag(network)
                    }
                }
            }

            Section("Security Configuration") {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Signatures Required")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    HStack {
                        Stepper(
                            "\(customConfig.requiredSignatures) of \(customConfig.totalCosigners)",
                            value: $customConfig.requiredSignatures,
                            in: 1...customConfig.totalCosigners
                        )
                    }

                    Text("Total Cosigners")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Stepper(
                        "\(customConfig.totalCosigners) signers",
                        value: $customConfig.totalCosigners,
                        in: customConfig.requiredSignatures...7
                    )
                }
            }

            Section("Key Sources") {
                Toggle("Device Secure Enclave", isOn: $customConfig.includeDeviceKey)
                Toggle("Apple Passkey", isOn: $customConfig.includePasskey)
                Toggle("Guardian Key Service", isOn: $customConfig.includeGuardianKey)

                if !customConfig.hardwareWallets.isEmpty {
                    ForEach(customConfig.hardwareWallets, id: \.self) { hwType in
                        HStack {
                            Image(systemName: "externaldrive")
                            Text(hwType.displayName)
                        }
                    }
                }

                Button("Add Hardware Wallet") {
                    // Show hardware wallet selection
                }
            }

            Section("Advanced") {
                Picker("Script Type", selection: $customConfig.scriptType) {
                    ForEach(BitcoinScriptType.allCases, id: \.self) { type in
                        Text(type.displayName)
                            .tag(type)
                    }
                }
            }
        }
    }

    // MARK: - Step 3: Review

    private var reviewStep: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Wallet Summary Card
                VStack(spacing: 16) {
                    HStack {
                        WalletIcon(type: customConfig.walletType, size: 60)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(walletName)
                                .font(.title2)
                                .fontWeight(.bold)

                            Text(customConfig.walletType.displayName)
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            Text("\(customConfig.requiredSignatures) of \(customConfig.totalCosigners) signatures required")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()
                    }
                }
                .padding(20)
                .background(Color(.systemBackground))
                .cornerRadius(12)

                // Security Features
                VStack(alignment: .leading, spacing: 12) {
                    Text("Security Features")
                        .font(.headline)

                    SecurityFeatureRow(
                        title: "Hardware Security",
                        description: "Keys protected by device Secure Enclave",
                        isEnabled: customConfig.includeDeviceKey
                    )

                    SecurityFeatureRow(
                        title: "Biometric Backup",
                        description: "Apple Passkey for seamless recovery",
                        isEnabled: customConfig.includePasskey
                    )

                    SecurityFeatureRow(
                        title: "Guardian Service",
                        description: "Professional key custody service",
                        isEnabled: customConfig.includeGuardianKey
                    )

                    SecurityFeatureRow(
                        title: "Hardware Wallets",
                        description: "\(customConfig.hardwareWallets.count) external devices",
                        isEnabled: !customConfig.hardwareWallets.isEmpty
                    )
                }
                .padding(20)
                .background(Color(.systemBackground))
                .cornerRadius(12)

                // Important Notes
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        Text("Important Notes")
                            .font(.headline)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        BulletPoint(text: "No seed phrases - keys are distributed across multiple secure locations")
                        BulletPoint(text: "Recovery requires \(customConfig.requiredSignatures) of your configured signing methods")
                        BulletPoint(text: "Wallet creation will initialize all signing devices")
                        BulletPoint(text: "This process cannot be undone - please review carefully")
                    }
                }
                .padding(20)
                .background(Color(.systemBackground))
                .cornerRadius(12)
            }
            .padding()
        }
    }

    // MARK: - Step 4: Creation

    private var creationStep: some View {
        VStack(spacing: 32) {
            if isCreating {
                VStack(spacing: 24) {
                    ProgressView()
                        .scaleEffect(1.5)

                    VStack(spacing: 8) {
                        Text("Creating Wallet...")
                            .font(.headline)

                        Text("Initializing secure keys and verifying hardware")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            } else {
                VStack(spacing: 24) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.green)

                    VStack(spacing: 12) {
                        Text("Wallet Created Successfully!")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Text("Your secure multisig wallet is ready to use")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    Button("Get Started") {
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
        }
        .padding()
        .onAppear {
            if currentStep == 3 && !isCreating {
                createWallet()
            }
        }
    }

    // MARK: - Navigation Buttons

    private var navigationButtons: some View {
        HStack {
            if currentStep > 0 && currentStep < 3 {
                Button("Back") {
                    withAnimation {
                        currentStep -= 1
                    }
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            if currentStep < 2 {
                Button("Next") {
                    withAnimation {
                        currentStep += 1
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(walletName.isEmpty || (currentStep == 1 && !isConfigurationValid))
            } else if currentStep == 2 {
                Button("Create Wallet") {
                    withAnimation {
                        currentStep = 3
                    }
                }
                .buttonStyle(.borderedProminent)
                .fontWeight(.semibold)
            }
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Helper Properties

    private var isConfigurationValid: Bool {
        customConfig.requiredSignatures <= customConfig.totalCosigners &&
        customConfig.requiredSignatures >= 1 &&
        (customConfig.includeDeviceKey || customConfig.includePasskey || customConfig.includeGuardianKey || !customConfig.hardwareWallets.isEmpty)
    }

    // MARK: - Actions

    private func createWallet() {
        isCreating = true

        Task {
            let success = await viewModel.createNewWallet(
                name: walletName,
                config: customConfig
            )

            await MainActor.run {
                if success {
                    isCreating = false
                } else {
                    currentStep = 2
                    isCreating = false
                    errorMessage = "Failed to create wallet. Please try again."
                    showingError = true
                }
            }
        }
    }
}

// MARK: - Supporting Views

private struct PresetCard: View {
    let preset: WalletPreset
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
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

                HStack {
                    ForEach(preset.features, id: \.self) { feature in
                        FeatureBadge(feature: feature)
                    }
                    Spacer()
                }
            }
            .padding(20)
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

private struct CustomConfigCard: View {
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                Image(systemName: "slider.horizontal.3")
                    .font(.title)
                    .foregroundColor(.purple)
                    .frame(width: 44, height: 44)
                    .background(Color.purple.opacity(0.1))
                    .cornerRadius(8)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Custom Configuration")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text("Configure your own security setup")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.blue)
                }
            }
            .padding(20)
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

private struct SecurityFeatureRow: View {
    let title: String
    let description: String
    let isEnabled: Bool

    var body: some View {
        HStack {
            Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isEnabled ? .green : .secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(isEnabled ? .primary : .secondary)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
    }
}

private struct BulletPoint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundColor(.secondary)

            Text(text)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
}

private struct WalletIcon: View {
    let type: WalletType
    let size: CGFloat

    var body: some View {
        Image(systemName: iconName)
            .font(.system(size: size * 0.4))
            .foregroundColor(iconColor)
            .frame(width: size, height: size)
            .background(iconColor.opacity(0.1))
            .cornerRadius(size * 0.2)
    }

    private var iconName: String {
        switch type {
        case .standard: return "wallet.pass.fill"
        case .vault: return "lock.shield.fill"
        case .inheritance: return "person.2.fill"
        case .corporate: return "building.2.fill"
        }
    }

    private var iconColor: Color {
        switch type {
        case .standard: return .blue
        case .vault: return .orange
        case .inheritance: return .purple
        case .corporate: return .green
        }
    }
}