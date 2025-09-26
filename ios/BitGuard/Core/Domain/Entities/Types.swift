//
//  Types.swift
//  BitGuard
//
//  Core types and enumerations for BitGuard wallet.
//

import Foundation
import Combine

// MARK: - Wallet Types

public enum WalletType: String, Codable, CaseIterable {
    case standard = "standard"
    case multisig = "multisig"
    case watchOnly = "watch_only"

    public var displayName: String {
        switch self {
        case .standard:
            return "Standard Wallet"
        case .multisig:
            return "Multisig Wallet"
        case .watchOnly:
            return "Watch-Only Wallet"
        }
    }
}

public enum WalletStatus: String, Codable {
    case active = "active"
    case inactive = "inactive"
    case syncing = "syncing"
    case error = "error"

    public var displayName: String {
        switch self {
        case .active:
            return "Active"
        case .inactive:
            return "Inactive"
        case .syncing:
            return "Syncing"
        case .error:
            return "Error"
        }
    }
}

// MARK: - Bitcoin Network

public enum BitcoinNetwork: String, Codable, CaseIterable {
    case mainnet = "mainnet"
    case testnet = "testnet"
    case signet = "signet"
    case regtest = "regtest"

    public var displayName: String {
        switch self {
        case .mainnet:
            return "Bitcoin Mainnet"
        case .testnet:
            return "Bitcoin Testnet"
        case .signet:
            return "Bitcoin Signet"
        case .regtest:
            return "Bitcoin Regtest"
        }
    }

    public var addressPrefix: String {
        switch self {
        case .mainnet:
            return "bc1"
        case .testnet, .signet, .regtest:
            return "tb1"
        }
    }
}

// MARK: - Script Types

public enum ScriptType: String, Codable, CaseIterable {
    case p2pkh = "p2pkh"           // Legacy
    case p2sh = "p2sh"             // SegWit-wrapped
    case p2wpkh = "p2wpkh"         // Native SegWit
    case p2wsh = "p2wsh"           // Native SegWit Multisig
    case p2tr = "p2tr"             // Taproot

    public var displayName: String {
        switch self {
        case .p2pkh:
            return "Legacy (P2PKH)"
        case .p2sh:
            return "SegWit-wrapped (P2SH)"
        case .p2wpkh:
            return "Native SegWit (P2WPKH)"
        case .p2wsh:
            return "SegWit Multisig (P2WSH)"
        case .p2tr:
            return "Taproot (P2TR)"
        }
    }

    public var isSegWit: Bool {
        switch self {
        case .p2wpkh, .p2wsh, .p2tr:
            return true
        case .p2pkh, .p2sh:
            return false
        }
    }
}

// MARK: - Transaction Types

public enum TransactionType: String, Codable {
    case sent = "sent"
    case received = "received"
    case internal = "internal"       // Internal transfer between addresses
}

public enum TransactionStatus: String, Codable {
    case pending = "pending"
    case pendingSignatures = "pending_signatures"
    case signed = "signed"
    case broadcasted = "broadcasted"
    case confirmed = "confirmed"
    case failed = "failed"

    public var displayName: String {
        switch self {
        case .pending:
            return "Pending"
        case .pendingSignatures:
            return "Pending Signatures"
        case .signed:
            return "Signed"
        case .broadcasted:
            return "Broadcasted"
        case .confirmed:
            return "Confirmed"
        case .failed:
            return "Failed"
        }
    }

    public var isComplete: Bool {
        return self == .confirmed
    }

    public var requiresAction: Bool {
        return self == .pendingSignatures
    }
}

// MARK: - Hardware Wallet Types

public enum HardwareWalletType: String, Codable, CaseIterable {
    case ledger = "ledger"
    case trezor = "trezor"
    case coldcard = "coldcard"
    case bitbox = "bitbox"

    public var displayName: String {
        switch self {
        case .ledger:
            return "Ledger"
        case .trezor:
            return "Trezor"
        case .coldcard:
            return "Coldcard"
        case .bitbox:
            return "BitBox"
        }
    }

    public var supportsBluetooth: Bool {
        switch self {
        case .ledger:
            return true
        case .trezor, .coldcard, .bitbox:
            return false
        }
    }
}

// MARK: - Key Sources

public enum KeySource: String, Codable {
    case secureEnclave = "secure_enclave"
    case passkey = "passkey"
    case ledger = "ledger"
    case trezor = "trezor"
    case coldcard = "coldcard"
    case bitbox = "bitbox"
    case guardian = "guardian"
    case imported = "imported"

    public var displayName: String {
        switch self {
        case .secureEnclave:
            return "This Device"
        case .passkey:
            return "Passkey"
        case .ledger:
            return "Ledger"
        case .trezor:
            return "Trezor"
        case .coldcard:
            return "Coldcard"
        case .bitbox:
            return "BitBox"
        case .guardian:
            return "Guardian Service"
        case .imported:
            return "Imported Key"
        }
    }

    public var requiresDevice: Bool {
        switch self {
        case .ledger, .trezor, .coldcard, .bitbox:
            return true
        case .secureEnclave, .passkey, .guardian, .imported:
            return false
        }
    }
}

// MARK: - Fee Priority

public enum FeePriority: String, Codable, CaseIterable {
    case low = "low"
    case normal = "normal"
    case high = "high"

    public var displayName: String {
        switch self {
        case .low:
            return "Low Priority"
        case .normal:
            return "Normal"
        case .high:
            return "High Priority"
        }
    }

    public var estimatedBlocks: Int {
        switch self {
        case .low:
            return 6      // ~1 hour
        case .normal:
            return 3      // ~30 minutes
        case .high:
            return 1      // ~10 minutes
        }
    }
}

// MARK: - Address Types

public enum AddressType: String, Codable {
    case receive = "receive"
    case change = "change"

    public var displayName: String {
        switch self {
        case .receive:
            return "Receive"
        case .change:
            return "Change"
        }
    }
}

// MARK: - Cryptographic Types

public struct PublicKey: Codable, Equatable {
    public let hex: String
    public let xpub: String
    public let derivationPath: String

    public init(hex: String, xpub: String, derivationPath: String) {
        self.hex = hex
        self.xpub = xpub
        self.derivationPath = derivationPath
    }
}

public struct EncryptedKey: Codable {
    public let encryptedData: Data
    public let iv: Data
    public let keyId: String

    public init(encryptedData: Data, iv: Data, keyId: String) {
        self.encryptedData = encryptedData
        self.iv = iv
        self.keyId = keyId
    }
}

// MARK: - Wallet Cosigner

public struct WalletCosigner: Codable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let publicKey: PublicKey
    public let keySource: KeySource
    public let fingerprint: String
    public let createdAt: Date
    public var isAvailable: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        publicKey: PublicKey,
        keySource: KeySource,
        fingerprint: String,
        createdAt: Date = Date(),
        isAvailable: Bool = true
    ) {
        self.id = id
        self.name = name
        self.publicKey = publicKey
        self.keySource = keySource
        self.fingerprint = fingerprint
        self.createdAt = createdAt
        self.isAvailable = isAvailable
    }
}

// MARK: - Multisig Configuration

public struct MultisigConfiguration: Codable, Equatable {
    public let requiredSignatures: Int
    public let totalCosigners: Int
    public let cosigners: [WalletCosigner]
    public let scriptType: ScriptType
    public let derivationPath: DerivationPath

    public init(
        requiredSignatures: Int,
        totalCosigners: Int,
        cosigners: [WalletCosigner],
        scriptType: ScriptType,
        derivationPath: DerivationPath = DerivationPath.standard
    ) {
        self.requiredSignatures = requiredSignatures
        self.totalCosigners = totalCosigners
        self.cosigners = cosigners
        self.scriptType = scriptType
        self.derivationPath = derivationPath
    }

    public var isValid: Bool {
        return requiredSignatures > 0 &&
               requiredSignatures <= totalCosigners &&
               cosigners.count == totalCosigners &&
               totalCosigners <= 7 // Bitcoin multisig limit
    }

    public var displayName: String {
        return "\(requiredSignatures)-of-\(totalCosigners)"
    }
}

// MARK: - Derivation Path

public struct DerivationPath: Codable, Equatable {
    public let purpose: Int
    public let coinType: Int
    public let account: Int
    public let change: Int?
    public let index: Int?

    public init(purpose: Int, coinType: Int, account: Int, change: Int? = nil, index: Int? = nil) {
        self.purpose = purpose
        self.coinType = coinType
        self.account = account
        self.change = change
        self.index = index
    }

    public var string: String {
        var path = "m/\(purpose)'/\(coinType)'/\(account)'"
        if let change = change {
            path += "/\(change)"
            if let index = index {
                path += "/\(index)"
            }
        }
        return path
    }

    public static let standard = DerivationPath(purpose: 84, coinType: 0, account: 0) // BIP-84 (Native SegWit)
    public static let multisig = DerivationPath(purpose: 48, coinType: 0, account: 0)  // BIP-48 (Multisig)
    public static let taproot = DerivationPath(purpose: 86, coinType: 0, account: 0)   // BIP-86 (Taproot)
}

// MARK: - Network Transaction

public struct NetworkTransaction: Codable, Equatable {
    public let txid: String
    public let blockHeight: Int?
    public let blockTime: Date?
    public let confirmations: Int
    public let fee: Satoshi
    public let inputs: [TransactionInput]
    public let outputs: [TransactionOutput]

    public init(
        txid: String,
        blockHeight: Int? = nil,
        blockTime: Date? = nil,
        confirmations: Int = 0,
        fee: Satoshi,
        inputs: [TransactionInput],
        outputs: [TransactionOutput]
    ) {
        self.txid = txid
        self.blockHeight = blockHeight
        self.blockTime = blockTime
        self.confirmations = confirmations
        self.fee = fee
        self.inputs = inputs
        self.outputs = outputs
    }
}

// MARK: - Transaction Input/Output

public struct TransactionInput: Codable, Equatable {
    public let previousTxid: String
    public let outputIndex: UInt32
    public let address: String?
    public let amount: Satoshi

    public init(previousTxid: String, outputIndex: UInt32, address: String?, amount: Satoshi) {
        self.previousTxid = previousTxid
        self.outputIndex = outputIndex
        self.address = address
        self.amount = amount
    }
}

public struct TransactionOutput: Codable, Equatable {
    public let address: String
    public let amount: Satoshi
    public let isChange: Bool

    public init(address: String, amount: Satoshi, isChange: Bool = false) {
        self.address = address
        self.amount = amount
        self.isChange = isChange
    }
}

// MARK: - Transaction Notification

public struct TransactionNotification {
    public let txid: String
    public let address: String
    public let amount: Satoshi
    public let confirmations: Int

    public init(txid: String, address: String, amount: Satoshi, confirmations: Int) {
        self.txid = txid
        self.address = address
        self.amount = amount
        self.confirmations = confirmations
    }
}

// MARK: - PSBT

public struct PSBT: Codable {
    public let base64String: String
    public let isComplete: Bool
    public let signatures: [String: Data]

    public init(base64String: String = "", isComplete: Bool = false, signatures: [String: Data] = [:]) {
        self.base64String = base64String
        self.isComplete = isComplete
        self.signatures = signatures
    }
}