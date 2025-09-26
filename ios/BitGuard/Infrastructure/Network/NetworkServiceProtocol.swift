//
//  NetworkServiceProtocol.swift
//  BitGuard
//
//  Network service protocol for Bitcoin blockchain communication.
//

import Foundation
import Combine

// MARK: - Network Service Protocol

public protocol NetworkServiceProtocol {
    /// Fetch balance for given addresses
    func fetchBalance(for addresses: [String]) async throws -> [String: UInt64]

    /// Fetch transaction history for addresses
    func fetchTransactionHistory(for addresses: [String], limit: Int) async throws -> [NetworkTransaction]

    /// Fetch unspent outputs (UTXOs) for addresses
    func fetchUnspentOutputs(for addresses: [String]) async throws -> [UTXO]

    /// Broadcast a raw transaction to the network
    func broadcastTransaction(_ rawTransaction: String) async throws -> String

    /// Estimate fee for given priority
    func estimateFee(priority: FeePriority) async throws -> Double

    /// Fetch current block height
    func fetchBlockHeight() async throws -> Int

    /// Fetch specific transaction by ID
    func fetchTransaction(txid: String) async throws -> NetworkTransaction?

    /// Subscribe to transaction notifications for addresses
    func subscribe(to addresses: [String]) -> AnyPublisher<TransactionNotification, Never>
}

// MARK: - UTXO Extension

extension UTXO {
    public init(
        txid: String,
        outputIndex: UInt32,
        address: String,
        amount: Satoshi,
        confirmations: Int = 0
    ) {
        self.txid = txid
        self.outputIndex = outputIndex
        self.address = address
        self.amount = amount
        self.confirmations = confirmations
    }
}