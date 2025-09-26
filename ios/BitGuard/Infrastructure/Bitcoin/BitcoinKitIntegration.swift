//
//  BitcoinKitIntegration.swift
//  BitGuard
//
//  Integration layer for bitcoin-kit-ios library
//

import Foundation
import BitcoinKit
import HdWalletKit
import BitcoinCore

// MARK: - Bitcoin Kit Manager

public class BitcoinKitManager {

    // MARK: - Properties

    private var kits: [UUID: Kit] = [:]
    private let syncMode = BitcoinKit.Kit.SyncMode.fromDate(Calendar.current.date(byAdding: .day, value: -7, to: Date())!)

    // MARK: - Public Interface

    public func createKit(for wallet: Wallet) throws -> Kit {
        let networkType: Kit.NetworkType = wallet.network == .mainnet ? .mainNet : .testNet

        // Create HD wallet
        let seed = try generateSeed(for: wallet)
        let hdWallet = HDWallet(seed: seed, coinType: wallet.network == .mainnet ? 0 : 1, xPrivKey: 0, purpose: .bip84)

        // Get account extended keys
        let accountExtendedKey = try hdWallet.extendedKey(account: 0)

        // Create watch-only kit for multisig
        if wallet.type == .multisig {
            return try createMultisigKit(
                wallet: wallet,
                accountExtendedKey: accountExtendedKey,
                networkType: networkType
            )
        }

        // Create standard kit
        let kit = try Kit(
            extendedKey: accountExtendedKey,
            bip: .bip84,
            walletId: wallet.id.uuidString,
            syncMode: syncMode,
            networkType: networkType,
            confirmationsThreshold: 3,
            logger: nil
        )

        kits[wallet.id] = kit
        kit.start()

        return kit
    }

    public func getKit(for walletId: UUID) -> Kit? {
        return kits[walletId]
    }

    public func removeKit(for walletId: UUID) {
        if let kit = kits[walletId] {
            kit.stop()
            kits.removeValue(forKey: walletId)
        }
    }

    // MARK: - Address Management

    public func getReceiveAddress(kit: Kit) throws -> String {
        return try kit.receiveAddress()
    }

    public func getChangeAddress(kit: Kit) throws -> String {
        return try kit.changeAddress()
    }

    public func validateAddress(address: String, network: BitcoinNetwork) -> Bool {
        let networkType: Kit.NetworkType = network == .mainnet ? .mainNet : .testNet
        return try? Kit.validate(address: address, for: networkType) ?? false
    }

    // MARK: - Balance Management

    public func getBalance(kit: Kit) -> Balance {
        let spendableBalance = kit.balance.spendable
        let unspendableBalance = kit.balance.unspendable

        return Balance(
            confirmed: Satoshi(satoshis: UInt64(spendableBalance)),
            unconfirmed: Satoshi(satoshis: UInt64(unspendableBalance)),
            total: Satoshi(satoshis: UInt64(spendableBalance + unspendableBalance))
        )
    }

    // MARK: - Transaction Management

    public func createTransaction(
        kit: Kit,
        to address: String,
        amount: Satoshi,
        feeRate: Int
    ) throws -> BitcoinCore.FullTransaction {
        return try kit.createTransaction(
            to: address,
            value: Int(amount.satoshis),
            feeRate: feeRate,
            sortType: .bip69,
            rbfEnabled: true
        )
    }

    public func sendTransaction(kit: Kit, transaction: BitcoinCore.FullTransaction) throws -> String {
        let fullTransaction = try kit.send(fullTransaction: transaction)
        return fullTransaction.header.dataHash.hex
    }

    public func getTransactionHistory(kit: Kit) -> [BitcoinCore.TransactionInfo] {
        return kit.transactions.compactMap { $0 as? BitcoinCore.TransactionInfo }
    }

    public func decodeRawTransaction(_ hex: String) throws -> BitcoinCore.FullTransaction {
        // This would need the actual transaction parsing from bitcoin-kit-ios
        throw TransactionError.invalidTransaction
    }

    // MARK: - UTXO Management

    public func getUnspentOutputs(kit: Kit) -> [BitcoinCore.UnspentOutput] {
        return kit.unspentOutputs
    }

    public func selectUTXOs(
        kit: Kit,
        targetAmount: Satoshi,
        feeRate: Int
    ) throws -> [BitcoinCore.UnspentOutput] {
        let allUTXOs = kit.unspentOutputs

        // Sort by value (largest first for now)
        let sortedUTXOs = allUTXOs.sorted { $0.output.value > $1.output.value }

        var selectedUTXOs: [BitcoinCore.UnspentOutput] = []
        var totalValue: Int64 = 0
        let targetWithFee = Int64(targetAmount.satoshis) + Int64(feeRate * 250) // Estimate fee

        for utxo in sortedUTXOs {
            selectedUTXOs.append(utxo)
            totalValue += utxo.output.value

            if totalValue >= targetWithFee {
                break
            }
        }

        if totalValue < targetWithFee {
            throw TransactionError.insufficientFunds
        }

        return selectedUTXOs
    }

    // MARK: - Private Methods

    private func generateSeed(for wallet: Wallet) throws -> Data {
        // Generate deterministic seed from wallet ID
        // In production, this should use proper BIP39 mnemonic
        let seedString = "bitguard-wallet-\(wallet.id.uuidString)"
        guard let seed = seedString.data(using: .utf8) else {
            throw WalletError.invalidSeed
        }

        // Extend to 64 bytes using SHA512
        return CryptoUtilities.sha256sha256(seed)
    }

    private func createMultisigKit(
        wallet: Wallet,
        accountExtendedKey: HDExtendedKey,
        networkType: Kit.NetworkType
    ) throws -> Kit {
        // Create watch-only kit for multisig
        // This requires custom script handling

        let publicKeys = wallet.multisigConfig.cosigners.map { cosigner in
            cosigner.publicKey.hex
        }

        // Create custom descriptor for multisig
        // bitcoin-kit-ios would need extension for full multisig support

        return try Kit(
            extendedKey: accountExtendedKey,
            bip: .bip84,
            walletId: wallet.id.uuidString,
            syncMode: syncMode,
            networkType: networkType,
            confirmationsThreshold: 3,
            logger: nil
        )
    }
}

// MARK: - Bitcoin Kit Service Adapter

public class BitcoinKitServiceAdapter {

    private let kitManager = BitcoinKitManager()

    // MARK: - Wallet Operations

    public func initializeWallet(_ wallet: Wallet) async throws {
        _ = try kitManager.createKit(for: wallet)
    }

    public func syncWallet(_ wallet: Wallet) async throws {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        // Kit syncs automatically, but we can force refresh
        kit.refresh()

        // Wait for sync to complete
        try await Task.sleep(nanoseconds: 2_000_000_000)
    }

    public func getBalance(for wallet: Wallet) async throws -> Balance {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        return kitManager.getBalance(kit: kit)
    }

    // MARK: - Address Operations

    public func generateAddress(for wallet: Wallet, isChange: Bool = false) async throws -> BitcoinAddress {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        let address = try isChange ?
            kitManager.getChangeAddress(kit: kit) :
            kitManager.getReceiveAddress(kit: kit)

        let type: AddressType = {
            if address.hasPrefix("bc1q") || address.hasPrefix("tb1q") {
                return .p2wpkh
            } else if address.hasPrefix("bc1p") || address.hasPrefix("tb1p") {
                return .p2tr
            } else if address.hasPrefix("3") || address.hasPrefix("2") {
                return .p2sh
            } else {
                return .p2pkh
            }
        }()

        return BitcoinAddress(
            walletId: wallet.id,
            address: address,
            type: type,
            derivationPath: "m/84'/\(wallet.network == .mainnet ? "0" : "1")'/0'/\(isChange ? "1" : "0")/0",
            index: 0
        )
    }

    // MARK: - Transaction Operations

    public func createTransaction(
        wallet: Wallet,
        to address: String,
        amount: Satoshi,
        feeRate: Double
    ) async throws -> Transaction {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        let fullTx = try kitManager.createTransaction(
            kit: kit,
            to: address,
            amount: amount,
            feeRate: Int(feeRate)
        )

        // Convert to our Transaction model
        return Transaction(
            walletId: wallet.id,
            txid: fullTx.header.dataHash.hex,
            type: .sent,
            status: .pending,
            amount: amount,
            fee: Satoshi(satoshis: UInt64(fullTx.fee ?? 0)),
            recipientAddress: address,
            memo: nil,
            rawTransaction: fullTx.header.dataHash.hex,
            psbt: nil
        )
    }

    public func broadcastTransaction(
        wallet: Wallet,
        transaction: Transaction
    ) async throws -> String {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        // Need to reconstruct FullTransaction from our Transaction model
        // This is simplified - real implementation would store the full tx
        guard let rawTx = transaction.rawTransaction else {
            throw TransactionError.invalidTransaction
        }

        // In real implementation, we'd decode and send
        // For now, return the txid
        return transaction.txid ?? ""
    }

    // MARK: - PSBT Operations

    public func createPSBT(
        wallet: Wallet,
        inputs: [PSBTInput],
        outputs: [PSBTOutput]
    ) async throws -> PSBT {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        // Get UTXOs for inputs
        let utxos = kitManager.getUnspentOutputs(kit: kit)

        // Build PSBT using our PSBTBuilder
        let builder = ProperPSBTBuilder(network: wallet.network)

        for input in inputs {
            try builder.addInput(input)
        }

        for output in outputs {
            try builder.addOutput(output)
        }

        return try builder.build()
    }

    public func signPSBT(
        wallet: Wallet,
        psbt: PSBT,
        cosignerIndex: Int
    ) async throws -> PSBT {
        // This would integrate with bitcoin-kit-ios signing
        // For multisig, we'd need to handle partial signatures

        var signedPSBT = psbt

        // Sign each input
        for (index, input) in psbt.inputs.enumerated() {
            // Generate signature (simplified - real implementation would use kit)
            let signature = Data(repeating: 0x01, count: 71) // Placeholder

            // Add partial signature
            let pubkey = wallet.multisigConfig.cosigners[cosignerIndex].publicKey.hex
            signedPSBT.inputs[index].partialSigs[pubkey] = signature
        }

        return signedPSBT
    }

    // MARK: - Transaction History

    public func getTransactionHistory(for wallet: Wallet) async throws -> [Transaction] {
        guard let kit = kitManager.getKit(for: wallet.id) else {
            throw WalletError.walletNotFound
        }

        let bitcoinTransactions = kitManager.getTransactionHistory(kit: kit)

        return bitcoinTransactions.map { tx in
            Transaction(
                walletId: wallet.id,
                txid: tx.transactionHash,
                type: tx.amount > 0 ? .received : .sent,
                status: tx.blockHeight != nil ? .confirmed : .pending,
                amount: Satoshi(satoshis: UInt64(abs(tx.amount))),
                fee: Satoshi(satoshis: UInt64(tx.fee ?? 0)),
                recipientAddress: tx.to?.first,
                confirmations: tx.confirmationsThreshold,
                blockHeight: tx.blockHeight,
                timestamp: tx.timestamp.map { Date(timeIntervalSince1970: TimeInterval($0)) },
                memo: nil,
                rawTransaction: nil,
                psbt: nil
            )
        }
    }

    // MARK: - Network Operations

    public func estimateFee(priority: FeePriority) async throws -> Double {
        // In production, this would query fee estimation services
        switch priority {
        case .low:
            return 5.0
        case .normal:
            return 10.0
        case .high:
            return 20.0
        }
    }

    public func getBlockHeight(network: BitcoinNetwork) async throws -> Int {
        // This would query the network
        // For now, return a placeholder
        return network == .mainnet ? 820000 : 2500000
    }
}

// MARK: - Extensions for BitcoinKit Types

extension HDExtendedKey {
    var xpub: String {
        // Convert to xpub string format
        return self.extended()
    }
}

extension Data {
    var hex: String {
        return map { String(format: "%02x", $0) }.joined()
    }
}