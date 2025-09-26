//
//  Transaction.swift
//  BitGuard
//
//  Bitcoin transaction entity with multisig support.
//

import Foundation

// MARK: - Transaction Entity

public struct Transaction: Identifiable, Codable, Equatable {
    public let id: UUID
    public let walletId: UUID
    public let txid: String?  // Bitcoin transaction ID (nil until broadcast)
    public let type: TransactionType
    public let status: TransactionStatus
    public let inputs: [TransactionInput]
    public let outputs: [TransactionOutput]
    public let fee: Satoshi
    public let feeRate: Double  // Satoshis per vByte
    public let memo: String?
    public let createdAt: Date
    public var updatedAt: Date
    public var broadcastAt: Date?
    public var confirmedAt: Date?
    public var blockHeight: Int?
    public var confirmations: Int
    public var psbt: PSBT?
    public var signatures: [TransactionSignature]
    public var metadata: TransactionMetadata

    public init(
        id: UUID = UUID(),
        walletId: UUID,
        txid: String? = nil,
        type: TransactionType,
        status: TransactionStatus = .draft,
        inputs: [TransactionInput] = [],
        outputs: [TransactionOutput] = [],
        fee: Satoshi = Satoshi.zero,
        feeRate: Double = 1.0,
        memo: String? = nil,
        createdAt: Date = Date(),
        confirmations: Int = 0,
        psbt: PSBT? = nil,
        signatures: [TransactionSignature] = [],
        metadata: TransactionMetadata = TransactionMetadata()
    ) {
        self.id = id
        self.walletId = walletId
        self.txid = txid
        self.type = type
        self.status = status
        self.inputs = inputs
        self.outputs = outputs
        self.fee = fee
        self.feeRate = feeRate
        self.memo = memo
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.broadcastAt = nil
        self.confirmedAt = nil
        self.blockHeight = nil
        self.confirmations = confirmations
        self.psbt = psbt
        self.signatures = signatures
        self.metadata = metadata
    }

    // Convenience initializer for simple transactions
    public init(
        id: UUID,
        walletId: UUID,
        type: TransactionType,
        status: TransactionStatus,
        amount: Satoshi,
        fee: Satoshi,
        recipientAddress: String,
        memo: String?,
        createdAt: Date
    ) {
        self.id = id
        self.walletId = walletId
        self.txid = nil
        self.type = type
        self.status = status
        self.inputs = []
        let output = TransactionOutput(
            address: recipientAddress,
            amount: amount,
            scriptPubKey: Data()
        )
        self.outputs = [output]
        self.fee = fee
        self.feeRate = 1.0
        self.memo = memo
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.broadcastAt = nil
        self.confirmedAt = nil
        self.blockHeight = nil
        self.confirmations = 0
        self.psbt = nil
        self.signatures = []
        self.metadata = TransactionMetadata()
    }
}

// MARK: - Transaction Type

public enum TransactionType: String, Codable, CaseIterable {
    case incoming = "incoming"
    case outgoing = "outgoing"
    case consolidation = "consolidation"
    case keyRotation = "key_rotation"
    case recovery = "recovery"

    public var icon: String {
        switch self {
        case .incoming: return "arrow.down.circle"
        case .outgoing: return "arrow.up.circle"
        case .consolidation: return "arrow.triangle.merge"
        case .keyRotation: return "key.rotation"
        case .recovery: return "arrow.uturn.backward.circle"
        }
    }

    public var color: String {
        switch self {
        case .incoming: return "green"
        case .outgoing: return "red"
        case .consolidation: return "blue"
        case .keyRotation: return "orange"
        case .recovery: return "purple"
        }
    }
}

// MARK: - Transaction Status

public enum TransactionStatus: String, Codable, CaseIterable {
    case draft = "draft"                    // Being created
    case pendingSignatures = "pending_signatures"  // Waiting for cosigners
    case signed = "signed"                  // Has required signatures
    case broadcasting = "broadcasting"      // Being broadcast
    case pending = "pending"                // In mempool
    case confirmed = "confirmed"            // In blockchain
    case failed = "failed"                  // Failed to broadcast
    case cancelled = "cancelled"            // User cancelled
    case replaced = "replaced"              // Replaced by RBF

    public var displayName: String {
        switch self {
        case .draft: return "Draft"
        case .pendingSignatures: return "Awaiting Signatures"
        case .signed: return "Ready to Send"
        case .broadcasting: return "Broadcasting"
        case .pending: return "Pending"
        case .confirmed: return "Confirmed"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        case .replaced: return "Replaced"
        }
    }

    public var isActive: Bool {
        switch self {
        case .draft, .pendingSignatures, .signed, .broadcasting, .pending:
            return true
        case .confirmed, .failed, .cancelled, .replaced:
            return false
        }
    }

    public var canBeCancelled: Bool {
        switch self {
        case .draft, .pendingSignatures, .signed:
            return true
        default:
            return false
        }
    }

    public var canUseRBF: Bool {
        switch self {
        case .pending:
            return true
        default:
            return false
        }
    }
}

// MARK: - Transaction Input

public struct TransactionInput: Codable, Equatable, Identifiable {
    public let id: UUID
    public let previousTxid: String
    public let previousOutputIndex: UInt32
    public let address: String?
    public let amount: Satoshi
    public let scriptSig: Data?
    public let witness: [Data]?
    public let sequence: UInt32

    public init(
        id: UUID = UUID(),
        previousTxid: String,
        previousOutputIndex: UInt32,
        address: String? = nil,
        amount: Satoshi,
        scriptSig: Data? = nil,
        witness: [Data]? = nil,
        sequence: UInt32 = 0xfffffffd  // RBF enabled
    ) {
        self.id = id
        self.previousTxid = previousTxid
        self.previousOutputIndex = previousOutputIndex
        self.address = address
        self.amount = amount
        self.scriptSig = scriptSig
        self.witness = witness
        self.sequence = sequence
    }

    public var isRBFEnabled: Bool {
        return sequence < 0xfffffffe
    }
}

// MARK: - Transaction Output

public struct TransactionOutput: Codable, Equatable, Identifiable {
    public let id: UUID
    public let address: String
    public let amount: Satoshi
    public let scriptPubKey: Data
    public let isChange: Bool
    public let derivationPath: String?

    public init(
        id: UUID = UUID(),
        address: String,
        amount: Satoshi,
        scriptPubKey: Data,
        isChange: Bool = false,
        derivationPath: String? = nil
    ) {
        self.id = id
        self.address = address
        self.amount = amount
        self.scriptPubKey = scriptPubKey
        self.isChange = isChange
        self.derivationPath = derivationPath
    }
}

// MARK: - Transaction Signature

public struct TransactionSignature: Codable, Equatable, Identifiable {
    public let id: UUID
    public let cosignerId: UUID
    public let cosignerName: String
    public let publicKey: String
    public let signature: Data
    public let signedAt: Date
    public let inputIndex: Int?  // Which input this signature is for

    public init(
        id: UUID = UUID(),
        cosignerId: UUID,
        cosignerName: String,
        publicKey: String,
        signature: Data,
        signedAt: Date = Date(),
        inputIndex: Int? = nil
    ) {
        self.id = id
        self.cosignerId = cosignerId
        self.cosignerName = cosignerName
        self.publicKey = publicKey
        self.signature = signature
        self.signedAt = signedAt
        self.inputIndex = inputIndex
    }
}

// MARK: - Transaction Metadata

public struct TransactionMetadata: Codable, Equatable {
    public var labels: [String]
    public var notes: String?
    public var category: String?
    public var exchangeRate: Decimal?  // BTC/USD at time of transaction
    public var rbfOriginalTxid: String?  // If this replaced another tx
    public var cpfpChildTxid: String?    // If this has a CPFP child
    public var customData: [String: String]

    public init(
        labels: [String] = [],
        notes: String? = nil,
        category: String? = nil,
        exchangeRate: Decimal? = nil,
        rbfOriginalTxid: String? = nil,
        cpfpChildTxid: String? = nil,
        customData: [String: String] = [:]
    ) {
        self.labels = labels
        self.notes = notes
        self.category = category
        self.exchangeRate = exchangeRate
        self.rbfOriginalTxid = rbfOriginalTxid
        self.cpfpChildTxid = cpfpChildTxid
        self.customData = customData
    }
}

// MARK: - Transaction Extensions

extension Transaction {

    // MARK: - Computed Properties

    public var amount: Satoshi {
        switch type {
        case .incoming:
            return outputs
                .filter { !$0.isChange }
                .reduce(0) { $0 + $1.amount }
        case .outgoing, .consolidation, .keyRotation, .recovery:
            return outputs
                .filter { !$0.isChange }
                .reduce(0) { $0 + $1.amount }
        }
    }

    public var totalInput: Satoshi {
        return inputs.reduce(0) { $0 + $1.amount }
    }

    public var totalOutput: Satoshi {
        return outputs.reduce(0) { $0 + $1.amount }
    }

    public var changeAmount: Satoshi {
        return outputs
            .filter { $0.isChange }
            .reduce(0) { $0 + $1.amount }
    }

    public var virtualSize: Int {
        // Simplified vSize calculation
        // In production, calculate actual witness-discounted size
        let baseSize = inputs.count * 148 + outputs.count * 34 + 10
        let witnessSize = inputs.count * 107  // Assuming P2WSH
        return baseSize + witnessSize / 4
    }

    public var effectiveFeeRate: Double {
        return Double(fee) / Double(virtualSize)
    }

    public var isHighPriority: Bool {
        return feeRate > 50  // Satoshis per vByte
    }

    public var estimatedConfirmationTime: String {
        if feeRate > 50 {
            return "~10 minutes"
        } else if feeRate > 20 {
            return "~30 minutes"
        } else if feeRate > 5 {
            return "~1 hour"
        } else {
            return "> 1 hour"
        }
    }

    public var requiresSignatures: Bool {
        return status == .draft || status == .pendingSignatures
    }

    public var canBroadcast: Bool {
        return status == .signed
    }

    public var isConfirmed: Bool {
        return status == .confirmed && confirmations > 0
    }

    public var isSafelyConfirmed: Bool {
        return confirmations >= 6
    }

    // MARK: - Methods

    public mutating func addSignature(_ signature: TransactionSignature) {
        signatures.append(signature)
        updatedAt = Date()

        // Check if we have enough signatures
        if let psbt = psbt,
           signatures.count >= 2 { // Mock requirement for demo
            status = .signed
        }
    }

    public mutating func markAsBroadcast(txid: String) {
        self.txid = txid
        self.status = .pending
        self.broadcastAt = Date()
        self.updatedAt = Date()
    }

    public mutating func markAsConfirmed(blockHeight: Int) {
        self.status = .confirmed
        self.blockHeight = blockHeight
        self.confirmedAt = Date()
        self.updatedAt = Date()
    }

    public mutating func updateConfirmations(_ count: Int) {
        self.confirmations = count
        self.updatedAt = Date()
    }

    public mutating func cancel() {
        guard canBeCancelled else { return }
        self.status = .cancelled
        self.updatedAt = Date()
    }

    public func canReplaceFee() -> Bool {
        return status == .pending && inputs.allSatisfy { $0.isRBFEnabled }
    }
}

// MARK: - Transaction Builder

public class TransactionBuilder {
    private var transaction: Transaction

    public init(walletId: UUID, type: TransactionType) {
        self.transaction = Transaction(
            walletId: walletId,
            type: type
        )
    }

    @discardableResult
    public func addInput(
        previousTxid: String,
        outputIndex: UInt32,
        amount: Satoshi,
        address: String? = nil
    ) -> Self {
        let input = TransactionInput(
            previousTxid: previousTxid,
            previousOutputIndex: outputIndex,
            address: address,
            amount: amount
        )
        transaction.inputs.append(input)
        return self
    }

    @discardableResult
    public func addOutput(
        address: String,
        amount: Satoshi,
        isChange: Bool = false
    ) -> Self {
        let output = TransactionOutput(
            address: address,
            amount: amount,
            scriptPubKey: Data(),  // Would be calculated from address
            isChange: isChange
        )
        transaction.outputs.append(output)
        return self
    }

    @discardableResult
    public func setFee(_ fee: Satoshi) -> Self {
        transaction.fee = fee
        transaction.feeRate = Double(fee) / Double(transaction.virtualSize)
        return self
    }

    @discardableResult
    public func setFeeRate(_ rate: Double) -> Self {
        transaction.feeRate = rate
        transaction.fee = Satoshi(rate * Double(transaction.virtualSize))
        return self
    }

    @discardableResult
    public func setMemo(_ memo: String) -> Self {
        transaction.memo = memo
        return self
    }

    @discardableResult
    public func setPSBT(_ psbt: PSBT) -> Self {
        transaction.psbt = psbt
        return self
    }

    public func build() -> Transaction {
        // Calculate fee if not set
        if transaction.fee == 0 && transaction.feeRate > 0 {
            transaction.fee = Satoshi(transaction.feeRate * Double(transaction.virtualSize))
        }

        // Set status based on signatures
        if transaction.signatures.isEmpty {
            transaction.status = .draft
        } else if let psbt = transaction.psbt,
                  transaction.signatures.count < 2 { // Mock requirement for demo
            transaction.status = .pendingSignatures
        } else {
            transaction.status = .signed
        }

        return transaction
    }
}