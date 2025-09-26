//
//  WalletViewModel.swift
//  BitGuard
//
//  Main wallet view model with Combine reactive patterns.
//

import Foundation
import Combine
import SwiftUI

@MainActor
public class WalletViewModel: ObservableObject {

    // MARK: - Published Properties

    @Published public var wallets: [Wallet] = []
    @Published public var activeWallet: Wallet?
    @Published public var isLoading: Bool = false
    @Published public var error: WalletError?
    @Published public var showingError: Bool = false
    @Published public var isRefreshing: Bool = false

    // Balance
    @Published public var totalBalance: Balance = .zero
    @Published public var selectedCurrency: Currency = .btc
    @Published public var exchangeRate: Decimal?

    // Transactions
    @Published public var recentTransactions: [Transaction] = []
    @Published public var pendingTransactions: [Transaction] = []

    // UI State
    @Published public var showingWalletSelector: Bool = false
    @Published public var showingCreateWallet: Bool = false
    @Published public var showingSend: Bool = false
    @Published public var showingReceive: Bool = false
    @Published public var showingSettings: Bool = false

    // MARK: - Dependencies

    private let walletService: WalletServiceProtocol
    private let networkService: NetworkServiceProtocol
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    public init(
        walletService: WalletServiceProtocol,
        networkService: NetworkServiceProtocol
    ) {
        self.walletService = walletService
        self.networkService = networkService

        setupBindings()
        loadWallets()
    }

    // MARK: - Public Methods

    public func refreshWallets() async {
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let allWallets = try await walletService.getAllWallets()
            wallets = allWallets

            if let active = activeWallet {
                activeWallet = allWallets.first { $0.id == active.id }
            } else if let first = allWallets.first {
                activeWallet = first
            }

            await refreshActiveWalletData()
        } catch {
            handleError(error)
        }
    }

    public func selectWallet(_ wallet: Wallet) {
        activeWallet = wallet
        Task {
            await refreshActiveWalletData()
        }
    }

    public func refreshBalance() async {
        guard let wallet = activeWallet else { return }

        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let balance = try await walletService.refreshBalance(walletId: wallet.id)
            activeWallet?.balance = balance
            totalBalance = balance

            // Update wallet in array
            if let index = wallets.firstIndex(where: { $0.id == wallet.id }) {
                wallets[index].balance = balance
            }
        } catch {
            handleError(error)
        }
    }

    public func generateReceiveAddress() async -> BitcoinAddress? {
        guard let wallet = activeWallet else { return nil }

        do {
            let address = try await walletService.generateReceiveAddress(walletId: wallet.id)
            return address
        } catch {
            handleError(error)
            return nil
        }
    }

    public func createTransaction(
        to address: String,
        amount: Satoshi,
        feeRate: Double,
        memo: String? = nil
    ) async -> Transaction? {
        guard let wallet = activeWallet else { return nil }

        isLoading = true
        defer { isLoading = false }

        do {
            let request = CreateTransactionRequest(
                walletId: wallet.id,
                recipientAddress: address,
                amount: amount,
                feeRate: feeRate,
                memo: memo
            )

            let transaction = try await walletService.createTransaction(request)
            recentTransactions.insert(transaction, at: 0)
            return transaction
        } catch {
            handleError(error)
            return nil
        }
    }

    public func toggleCurrency() {
        selectedCurrency = selectedCurrency == .btc ? .usd : .btc
    }

    // MARK: - Private Methods

    private func setupBindings() {
        // Monitor wallet service changes if available
        // This would connect to the wallet service's publishers
    }

    private func loadWallets() {
        Task {
            await refreshWallets()
        }
    }

    private func refreshActiveWalletData() async {
        guard let wallet = activeWallet else { return }

        // Refresh balance
        await refreshBalance()

        // Load recent transactions
        do {
            // This would come from the repository
            recentTransactions = [] // Placeholder
            pendingTransactions = recentTransactions.filter { $0.status.isActive }
        } catch {
            handleError(error)
        }
    }

    private func handleError(_ error: Error) {
        if let walletError = error as? WalletError {
            self.error = walletError
        } else {
            self.error = .unknown(error.localizedDescription)
        }
        showingError = true
    }
}

// MARK: - Helper Types

public enum Currency: String, CaseIterable {
    case btc = "BTC"
    case usd = "USD"
    case eur = "EUR"
    case gbp = "GBP"

    public var symbol: String {
        switch self {
        case .btc: return "₿"
        case .usd: return "$"
        case .eur: return "€"
        case .gbp: return "£"
        }
    }
}

extension WalletError {
    static func unknown(_ message: String) -> WalletError {
        return .notImplemented // Placeholder
    }
}

// MARK: - Computed Properties

extension WalletViewModel {
    public var formattedBalance: String {
        switch selectedCurrency {
        case .btc:
            return formatBTC(totalBalance.total)
        case .usd, .eur, .gbp:
            guard let rate = exchangeRate else { return "N/A" }
            let fiatAmount = totalBalance.total.btc * rate
            return "\(selectedCurrency.symbol)\(formatFiat(fiatAmount))"
        }
    }

    public var hasActiveWallet: Bool {
        activeWallet != nil
    }

    public var canSpend: Bool {
        guard let wallet = activeWallet else { return false }
        return wallet.canSign && totalBalance.available > 0
    }

    public var walletStatus: String {
        guard let wallet = activeWallet else { return "No Wallet" }

        switch wallet.status {
        case .active:
            return "Active"
        case .syncing:
            return "Syncing..."
        case .offline:
            return "Offline"
        case .locked:
            let available = wallet.availableSigners
            let required = wallet.multisigConfig.requiredSignatures
            return "Locked (\(available)/\(required) keys)"
        case .compromised:
            return "Security Alert"
        }
    }

    private func formatBTC(_ satoshis: Satoshi) -> String {
        let btc = satoshis.btc
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 8
        return "₿\(formatter.string(from: btc as NSNumber) ?? "0.00")"
    }

    private func formatFiat(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: amount as NSNumber) ?? "0.00"
    }
}

// MARK: - Transaction Management

extension WalletViewModel {
    public func signTransaction(_ transaction: Transaction) async -> Bool {
        guard let wallet = activeWallet else { return false }

        isLoading = true
        defer { isLoading = false }

        do {
            let signedTransaction = try await walletService.signTransaction(
                walletId: wallet.id,
                transactionId: transaction.id
            )

            // Update transaction in list
            if let index = recentTransactions.firstIndex(where: { $0.id == transaction.id }) {
                recentTransactions[index] = signedTransaction
            }

            return signedTransaction.status == .signed
        } catch {
            handleError(error)
            return false
        }
    }

    public func broadcastTransaction(_ transaction: Transaction) async -> Bool {
        isLoading = true
        defer { isLoading = false }

        do {
            let txid = try await walletService.broadcastTransaction(transaction)

            // Update transaction status
            if let index = recentTransactions.firstIndex(where: { $0.id == transaction.id }) {
                recentTransactions[index].markAsBroadcast(txid: txid)
            }

            // Refresh balance after broadcast
            await refreshBalance()

            return true
        } catch {
            handleError(error)
            return false
        }
    }
}

// MARK: - Wallet Creation

extension WalletViewModel {
    public func createNewWallet(
        name: String,
        config: WalletCreationConfig
    ) async -> Bool {
        isLoading = true
        defer { isLoading = false }

        do {
            let multisigConfig = MultisigConfiguration(
                requiredSignatures: config.requiredSignatures,
                totalCosigners: config.totalCosigners,
                cosigners: [], // Will be generated by service
                scriptType: config.scriptType
            )

            let request = CreateWalletRequest(
                name: name,
                type: config.walletType,
                config: multisigConfig,
                network: config.network,
                includeDeviceKey: config.includeDeviceKey,
                includePasskey: config.includePasskey,
                hardwareWallets: config.hardwareWallets,
                includeGuardianKey: config.includeGuardianKey
            )

            let wallet = try await walletService.createWallet(request)
            wallets.append(wallet)
            activeWallet = wallet

            return true
        } catch {
            handleError(error)
            return false
        }
    }
}

// MARK: - Wallet Creation Configuration

public struct WalletCreationConfig {
    public let name: String
    public let walletType: WalletType
    public let requiredSignatures: Int
    public let totalCosigners: Int
    public let scriptType: BitcoinScriptType
    public let network: BitcoinNetwork
    public let includeDeviceKey: Bool
    public let includePasskey: Bool
    public let hardwareWallets: [HardwareWalletType]
    public let includeGuardianKey: Bool

    public init(
        name: String,
        walletType: WalletType = .standard,
        requiredSignatures: Int = 2,
        totalCosigners: Int = 3,
        scriptType: BitcoinScriptType = .p2wsh,
        network: BitcoinNetwork = .mainnet,
        includeDeviceKey: Bool = true,
        includePasskey: Bool = true,
        hardwareWallets: [HardwareWalletType] = [],
        includeGuardianKey: Bool = false
    ) {
        self.name = name
        self.walletType = walletType
        self.requiredSignatures = requiredSignatures
        self.totalCosigners = totalCosigners
        self.scriptType = scriptType
        self.network = network
        self.includeDeviceKey = includeDeviceKey
        self.includePasskey = includePasskey
        self.hardwareWallets = hardwareWallets
        self.includeGuardianKey = includeGuardianKey
    }

    // Preset configurations
    public static let standard = WalletCreationConfig(
        name: "My Wallet",
        requiredSignatures: 2,
        totalCosigners: 3,
        includeDeviceKey: true,
        includePasskey: true,
        includeGuardianKey: false
    )

    public static let vault = WalletCreationConfig(
        name: "Security Vault",
        walletType: .vault,
        requiredSignatures: 2,
        totalCosigners: 3,
        includeDeviceKey: true,
        includePasskey: true,
        hardwareWallets: [.ledgerNanoX],
        includeGuardianKey: false
    )

    public static let backup = WalletCreationConfig(
        name: "Backup Wallet",
        requiredSignatures: 1,
        totalCosigners: 2,
        includeDeviceKey: true,
        includePasskey: true,
        includeGuardianKey: false
    )
}