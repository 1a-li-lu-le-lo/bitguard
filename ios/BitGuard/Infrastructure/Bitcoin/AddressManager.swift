//
//  AddressManager.swift
//  BitGuard
//
//  Bitcoin address generation and management.
//

import Foundation

// MARK: - Address Manager

public class AddressManager {

    // MARK: - Initialization

    public init() {}

    // MARK: - Public Methods

    /// Generate next address for wallet
    public func generateNextAddress(
        for walletId: UUID,
        xpub: String,
        type: ScriptType,
        isChange: Bool
    ) throws -> BitcoinAddress {
        // Mock implementation for demo
        let addressString = generateMockAddress(type: type)
        let index = Int.random(in: 0...1000)
        let derivationPath = "m/0/\(index)"

        return BitcoinAddress(
            walletId: walletId,
            address: addressString,
            type: type,
            derivationPath: derivationPath,
            index: index
        )
    }

    // MARK: - Private Methods

    private func generateMockAddress(type: ScriptType) -> String {
        switch type {
        case .p2wpkh:
            return "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kw508d6qejxtdg4y5r3zarvary0c5xw7k8"
        case .p2wsh:
            return "bc1qrp33g58q3gzqs8jr5qzj5g6e2pfrn7r8kt0a4q5kx6c2p5w9g20z8v0t8x"
        case .p2sh:
            return "3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy"
        case .p2pkh:
            return "1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2"
        case .p2tr:
            return "bc1p5cyxnuxmeuwuvkwfem96lqzszd02n6xdcjrs20cac6yqjjwudpxqkedrcr"
        }
    }
}

// MARK: - Transaction Builder

public struct TransactionBuilder {
    public let walletId: UUID
    public let type: TransactionType
    private var inputs: [TransactionInput] = []
    private var outputs: [TransactionOutput] = []
    private var fee: Satoshi = Satoshi.zero
    private var memo: String?
    private var psbt: PSBT?

    public init(walletId: UUID, type: TransactionType) {
        self.walletId = walletId
        self.type = type
    }

    public func addInput(previousTxid: String, outputIndex: UInt32, amount: Satoshi, address: String) -> TransactionBuilder {
        var builder = self
        let input = TransactionInput(
            previousTxid: previousTxid,
            outputIndex: outputIndex,
            address: address,
            amount: amount
        )
        builder.inputs.append(input)
        return builder
    }

    public func addOutput(address: String, amount: Satoshi, isChange: Bool) -> TransactionBuilder {
        var builder = self
        let output = TransactionOutput(
            address: address,
            amount: amount,
            isChange: isChange
        )
        builder.outputs.append(output)
        return builder
    }

    public func setFee(_ fee: Satoshi) -> TransactionBuilder {
        var builder = self
        builder.fee = fee
        return builder
    }

    public func setMemo(_ memo: String?) -> TransactionBuilder {
        var builder = self
        builder.memo = memo
        return builder
    }

    public func setPSBT(_ psbt: PSBT) -> TransactionBuilder {
        var builder = self
        builder.psbt = psbt
        return builder
    }

    public func build() -> Transaction {
        return Transaction(
            id: UUID(),
            walletId: walletId,
            type: type,
            status: .pending,
            amount: outputs.filter { !$0.isChange }.reduce(Satoshi.zero) { $0 + $1.amount },
            fee: fee,
            recipientAddress: outputs.first?.address ?? "",
            memo: memo,
            createdAt: Date(),
            inputs: inputs,
            outputs: outputs,
            psbt: psbt
        )
    }
}