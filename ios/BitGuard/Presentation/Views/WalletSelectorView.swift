//
//  WalletSelectorView.swift
//  BitGuard
//
//  Wallet selection interface with creation options.
//

import SwiftUI

public struct WalletSelectorView: View {
    @ObservedObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationView {
            List {
                if !viewModel.wallets.isEmpty {
                    Section("My Wallets") {
                        ForEach(viewModel.wallets) { wallet in
                            WalletRow(
                                wallet: wallet,
                                isSelected: wallet.id == viewModel.activeWallet?.id
                            ) {
                                viewModel.selectWallet(wallet)
                                dismiss()
                            }
                        }
                    }
                } else {
                    Section {
                        VStack(spacing: 16) {
                            Image(systemName: "wallet.pass")
                                .font(.system(size: 48))
                                .foregroundColor(.secondary)

                            VStack(spacing: 8) {
                                Text("No Wallets Yet")
                                    .font(.headline)

                                Text("Create your first secure multisig wallet")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    }
                }

                Section("Quick Create") {
                    ForEach(WalletPreset.allCases, id: \.self) { preset in
                        WalletPresetRow(preset: preset) {
                            viewModel.showingCreateWallet = true
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Select Wallet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("New Wallet") {
                        viewModel.showingCreateWallet = true
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Wallet Row

private struct WalletRow: View {
    let wallet: Wallet
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                WalletIcon(type: wallet.type, size: 44)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(wallet.name)
                            .font(.headline)
                            .foregroundColor(.primary)

                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.blue)
                        }
                    }

                    Text(wallet.type.displayName)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    HStack {
                        StatusBadge(status: wallet.status)

                        Text("•")
                            .foregroundColor(.secondary)

                        Text("\(wallet.multisigConfig.requiredSignatures) of \(wallet.multisigConfig.totalCosigners)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("₿\(wallet.balance.total.btc, specifier: "%.8f")")
                        .font(.headline)
                        .foregroundColor(.primary)

                    if wallet.balance.available != wallet.balance.total {
                        Text("₿\(wallet.balance.available.btc, specifier: "%.8f") available")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Wallet Preset Row

private struct WalletPresetRow: View {
    let preset: WalletPreset
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                Image(systemName: preset.icon)
                    .font(.title2)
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

                    HStack {
                        ForEach(preset.features, id: \.self) { feature in
                            FeatureBadge(feature: feature)
                        }
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Supporting Views

private struct WalletIcon: View {
    let type: WalletType
    let size: CGFloat

    var body: some View {
        Image(systemName: iconName)
            .font(.system(size: size * 0.5))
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

private struct StatusBadge: View {
    let status: WalletStatus

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)

            Text(statusText)
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(statusColor.opacity(0.1))
        .cornerRadius(8)
    }

    private var statusColor: Color {
        switch status {
        case .active: return .green
        case .syncing: return .blue
        case .offline: return .gray
        case .locked: return .orange
        case .compromised: return .red
        }
    }

    private var statusText: String {
        switch status {
        case .active: return "Active"
        case .syncing: return "Syncing"
        case .offline: return "Offline"
        case .locked: return "Locked"
        case .compromised: return "Alert"
        }
    }
}

private struct FeatureBadge: View {
    let feature: String

    var body: some View {
        Text(feature)
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.blue.opacity(0.1))
            .foregroundColor(.blue)
            .cornerRadius(4)
    }
}

// MARK: - Wallet Presets

public enum WalletPreset: CaseIterable {
    case standard
    case vault
    case backup
    case inheritance

    var title: String {
        switch self {
        case .standard: return "Standard Wallet"
        case .vault: return "Security Vault"
        case .backup: return "Simple Backup"
        case .inheritance: return "Inheritance Vault"
        }
    }

    var description: String {
        switch self {
        case .standard: return "2-of-3 multisig with device, passkey, and hardware wallet"
        case .vault: return "Enhanced security with multiple hardware wallets"
        case .backup: return "1-of-2 setup for easy recovery"
        case .inheritance: return "Time-locked inheritance planning"
        }
    }

    var icon: String {
        switch self {
        case .standard: return "wallet.pass.fill"
        case .vault: return "lock.shield.fill"
        case .backup: return "externaldrive.fill"
        case .inheritance: return "person.2.fill"
        }
    }

    var color: Color {
        switch self {
        case .standard: return .blue
        case .vault: return .orange
        case .backup: return .green
        case .inheritance: return .purple
        }
    }

    var features: [String] {
        switch self {
        case .standard: return ["2-of-3", "Passkey", "Hardware"]
        case .vault: return ["2-of-3", "Multi-HW", "Air-Gap"]
        case .backup: return ["1-of-2", "Simple", "Recovery"]
        case .inheritance: return ["Time-Lock", "Guardian", "Legal"]
        }
    }

    var config: WalletCreationConfig {
        switch self {
        case .standard:
            return .standard
        case .vault:
            return .vault
        case .backup:
            return .backup
        case .inheritance:
            return WalletCreationConfig(
                name: "Inheritance Vault",
                walletType: .inheritance,
                requiredSignatures: 2,
                totalCosigners: 3,
                includeDeviceKey: true,
                includePasskey: true,
                includeGuardianKey: true
            )
        }
    }
}