//
//  WalletRepository.swift
//  BitGuard
//
//  Wallet persistence repository protocols and implementations.
//

import Foundation

// MARK: - Wallet Repository Protocol

public protocol WalletRepositoryProtocol {
    func save(_ wallet: Wallet) async throws
    func get(id: UUID) async throws -> Wallet?
    func getAll() async throws -> [Wallet]
    func update(_ wallet: Wallet) async throws
    func delete(id: UUID) async throws
    func saveTransaction(_ transaction: Transaction) async throws
    func getTransaction(id: UUID) async throws -> Transaction?
    func updateTransaction(_ transaction: Transaction) async throws
}

// MARK: - Mock Repository Implementation

public class MockWalletRepository: WalletRepositoryProtocol {
    private var wallets: [UUID: Wallet] = [:]
    private var transactions: [UUID: Transaction] = [:]

    public init() {}

    public func save(_ wallet: Wallet) async throws {
        wallets[wallet.id] = wallet
    }

    public func get(id: UUID) async throws -> Wallet? {
        return wallets[id]
    }

    public func getAll() async throws -> [Wallet] {
        return Array(wallets.values)
    }

    public func update(_ wallet: Wallet) async throws {
        wallets[wallet.id] = wallet
    }

    public func delete(id: UUID) async throws {
        wallets.removeValue(forKey: id)
    }

    public func saveTransaction(_ transaction: Transaction) async throws {
        transactions[transaction.id] = transaction
    }

    public func getTransaction(id: UUID) async throws -> Transaction? {
        return transactions[id]
    }

    public func updateTransaction(_ transaction: Transaction) async throws {
        transactions[transaction.id] = transaction
    }
}

// MARK: - Hardware Wallet Manager Protocol

public protocol HardwareWalletManagerProtocol {
    func connectWallet(type: HardwareWalletType) async throws -> Bool
    func getPublicKey(type: HardwareWalletType, derivationPath: String) async throws -> PublicKey
    func signTransaction(type: HardwareWalletType, psbt: PSBT) async throws -> PSBT
    func isConnected(type: HardwareWalletType) -> Bool
}

// MARK: - Mock Hardware Wallet Manager

public class MockHardwareWalletManager: HardwareWalletManagerProtocol {

    public init() {}

    public func connectWallet(type: HardwareWalletType) async throws -> Bool {
        // Mock connection
        return true
    }

    public func getPublicKey(type: HardwareWalletType, derivationPath: String) async throws -> PublicKey {
        // Mock public key
        return PublicKey(
            hex: "02" + String(repeating: "a", count: 64),
            xpub: "xpub" + String(repeating: "1", count: 107),
            derivationPath: derivationPath
        )
    }

    public func signTransaction(type: HardwareWalletType, psbt: PSBT) async throws -> PSBT {
        // Mock signature
        return PSBT(base64String: psbt.base64String, isComplete: true)
    }

    public func isConnected(type: HardwareWalletType) -> Bool {
        return false // Mock as disconnected for demo
    }
}