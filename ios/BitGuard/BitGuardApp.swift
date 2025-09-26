//
//  BitGuardApp.swift
//  BitGuard
//
//  Main app entry point for BitGuard wallet.
//

import SwiftUI

@main
struct BitGuardApp: App {

    // MARK: - App State

    @State private var hasCompletedOnboarding = false
    @State private var isAppLocked = true

    // MARK: - Services (Mock implementations for demo)

    private let walletService: WalletServiceProtocol = MockWalletService()
    private let networkService: NetworkServiceProtocol = MockNetworkService()

    var body: some Scene {
        WindowGroup {
            Group {
                if isAppLocked {
                    AppLockView {
                        isAppLocked = false
                    }
                } else if !hasCompletedOnboarding {
                    OnboardingView()
                        .onReceive(NotificationCenter.default.publisher(for: .onboardingCompleted)) { _ in
                            hasCompletedOnboarding = true
                        }
                } else {
                    WalletView(
                        walletService: walletService,
                        networkService: networkService
                    )
                }
            }
            .preferredColorScheme(nil) // Respect system setting
        }
    }
}

// MARK: - App Lock View

private struct AppLockView: View {
    let onUnlock: () -> Void

    @State private var isUnlocking = false

    var body: some View {
        ZStack {
            // Background
            BitGuardColors.backgroundPrimary
                .ignoresSafeArea()

            VStack(spacing: BitGuardSpacing.sectionLarge) {
                Spacer()

                // App icon and branding
                VStack(spacing: BitGuardSpacing.xl) {
                    Image(systemName: BitGuardSymbols.shieldFill)
                        .font(.system(size: 80))
                        .foregroundColor(BitGuardColors.primaryBlue)
                        .symbolRenderingMode(.hierarchical)

                    VStack(spacing: BitGuardSpacing.sm) {
                        Text("BitGuard")
                            .font(BitGuardTypography.largeTitle)
                            .foregroundColor(BitGuardColors.labelPrimary)

                        Text("Secure Bitcoin Wallet")
                            .font(BitGuardTypography.subheadline)
                            .foregroundColor(BitGuardColors.labelSecondary)
                    }
                }

                // Unlock instructions
                VStack(spacing: BitGuardSpacing.md) {
                    Image(systemName: BitGuardSymbols.faceID)
                        .font(.system(size: 32))
                        .foregroundColor(BitGuardColors.labelSecondary)
                        .symbolRenderingMode(.hierarchical)

                    Text("Use Face ID or Touch ID to unlock")
                        .font(BitGuardTypography.body)
                        .foregroundColor(BitGuardColors.labelSecondary)
                        .multilineTextAlignment(.center)
                }

                // Unlock button
                Button("Unlock BitGuard") {
                    authenticateUser()
                }
                .buttonStyle(BitGuardComponentStyles.PrimaryButton())
                .disabled(isUnlocking)
                .padding(.horizontal, BitGuardSpacing.screenPadding)

                Spacer()
            }
        }
    }

    private func authenticateUser() {
        isUnlocking = true

        // Simulate biometric authentication
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            isUnlocking = false
            onUnlock()
        }
    }
}

// MARK: - Mock Services for Demo

private class MockWalletService: WalletServiceProtocol {
    func getAllWallets() async throws -> [Wallet] {
        // Return demo wallet
        return [createDemoWallet()]
    }

    func createWallet(_ request: CreateWalletRequest) async throws -> Wallet {
        return createDemoWallet()
    }

    func refreshBalance(walletId: UUID) async throws -> Balance {
        return Balance(
            total: Satoshi(btc: 0.12345678),
            available: Satoshi(btc: 0.12000000),
            pending: Satoshi(btc: 0.00345678)
        )
    }

    func generateReceiveAddress(walletId: UUID) async throws -> BitcoinAddress {
        return BitcoinAddress(
            walletId: walletId,
            address: "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kw508d6qejxtdg4y5r3zarvary0c5xw7k8",
            type: .p2wpkh,
            derivationPath: "m/0/0",
            index: 0
        )
    }

    func createTransaction(_ request: CreateTransactionRequest) async throws -> Transaction {
        return Transaction(
            id: UUID(),
            walletId: request.walletId,
            type: .sent,
            status: .pending,
            amount: request.amount,
            fee: Satoshi(satoshis: 1000),
            recipientAddress: request.recipientAddress,
            memo: request.memo,
            createdAt: Date()
        )
    }

    func signTransaction(walletId: UUID, transactionId: UUID) async throws -> Transaction {
        // Return signed transaction
        return Transaction(
            id: transactionId,
            walletId: walletId,
            type: .sent,
            status: .signed,
            amount: Satoshi(btc: 0.01),
            fee: Satoshi(satoshis: 1000),
            recipientAddress: "bc1q...",
            memo: nil,
            createdAt: Date()
        )
    }

    func broadcastTransaction(_ transaction: Transaction) async throws -> String {
        return "tx123456789abcdef"
    }

    private func createDemoWallet() -> Wallet {
        return Wallet(
            id: UUID(),
            name: "My Secure Wallet",
            type: .standard,
            status: .active,
            network: .mainnet,
            multisigConfig: MultisigConfiguration(
                requiredSignatures: 2,
                totalCosigners: 3,
                cosigners: [],
                scriptType: .p2wsh
            ),
            balance: Balance(
                total: Satoshi(btc: 0.12345678),
                available: Satoshi(btc: 0.12000000),
                pending: Satoshi(btc: 0.00345678)
            ),
            createdAt: Date().addingTimeInterval(-86400 * 30), // 30 days ago
            lastSyncAt: Date(),
            canSign: true,
            availableSigners: 2
        )
    }
}

private class MockNetworkService: NetworkServiceProtocol {
    func fetchBalance(for addresses: [String]) async throws -> [String: UInt64] {
        return addresses.reduce(into: [:]) { result, address in
            result[address] = UInt64.random(in: 1000...100000000)
        }
    }

    func fetchTransactionHistory(for addresses: [String], limit: Int) async throws -> [NetworkTransaction] {
        return []
    }

    func fetchUnspentOutputs(for addresses: [String]) async throws -> [UTXO] {
        return []
    }

    func broadcastTransaction(_ rawTransaction: String) async throws -> String {
        return "tx123456789abcdef"
    }

    func estimateFee(priority: FeePriority) async throws -> Double {
        switch priority {
        case .low: return 1.0
        case .normal: return 3.0
        case .high: return 6.0
        }
    }

    func fetchBlockHeight() async throws -> Int {
        return 800000
    }

    func fetchTransaction(txid: String) async throws -> NetworkTransaction? {
        return nil
    }

    func subscribe(to addresses: [String]) -> AnyPublisher<TransactionNotification, Never> {
        return Empty().eraseToAnyPublisher()
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let onboardingCompleted = Notification.Name("onboardingCompleted")
}

// MARK: - Preview Support

#Preview("App Lock") {
    AppLockView {
        print("Unlocked!")
    }
}

#Preview("App Unlocked") {
    WalletView(
        walletService: MockWalletService(),
        networkService: MockNetworkService()
    )
}