//
//  Wallet.swift
//  BitGuard
//
//  Core wallet entity representing a multisignature Bitcoin wallet.
//

import Foundation

// MARK: - Wallet Entity

public struct Wallet: Identifiable, Codable, Equatable {
    public let id: UUID
    public let name: String
    public let type: WalletType
    public let multisigConfig: MultisigConfiguration
    public let network: BitcoinNetwork
    public let createdAt: Date
    public var updatedAt: Date
    public var balance: Balance
    public var addresses: [BitcoinAddress]
    public var transactions: [Transaction]
    public var metadata: WalletMetadata

    public init(
        id: UUID = UUID(),
        name: String,
        type: WalletType,
        multisigConfig: MultisigConfiguration,
        network: BitcoinNetwork = .mainnet,
        createdAt: Date = Date(),
        balance: Balance = .zero,
        addresses: [BitcoinAddress] = [],
        transactions: [Transaction] = [],
        metadata: WalletMetadata = WalletMetadata()
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.multisigConfig = multisigConfig
        self.network = network
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.balance = balance
        self.addresses = addresses
        self.transactions = transactions
        self.metadata = metadata
    }
}

// MARK: - Wallet Type

public enum WalletType: String, Codable, CaseIterable {
    case standard = "standard"          // Regular multisig
    case vault = "vault"                // High security vault
    case escrow = "escrow"              // Escrow wallet
    case inheritance = "inheritance"     // Inheritance planning

    public var displayName: String {
        switch self {
        case .standard: return "Standard Wallet"
        case .vault: return "Security Vault"
        case .escrow: return "Escrow Wallet"
        case .inheritance: return "Inheritance Wallet"
        }
    }

    public var icon: String {
        switch self {
        case .standard: return "wallet.pass"
        case .vault: return "lock.shield"
        case .escrow: return "hourglass"
        case .inheritance: return "person.2"
        }
    }
}

// MARK: - Multisig Configuration

public struct MultisigConfiguration: Codable, Equatable {
    public let requiredSignatures: Int  // M
    public let totalCosigners: Int      // N
    public let cosigners: [WalletCosigner]
    public let scriptType: BitcoinScriptType
    public let derivationPath: DerivationPath

    public init(
        requiredSignatures: Int,
        totalCosigners: Int,
        cosigners: [WalletCosigner],
        scriptType: BitcoinScriptType = .p2wsh,
        derivationPath: DerivationPath = .default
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
               totalCosigners <= 15  // Bitcoin script limit
    }

    public var shortDescription: String {
        return "\(requiredSignatures)-of-\(totalCosigners)"
    }
}

// MARK: - Wallet Cosigner

public struct WalletCosigner: Identifiable, Codable, Equatable {
    public let id: UUID
    public let name: String
    public let publicKey: PublicKey
    public let keySource: KeySource
    public let fingerprint: String
    public var isAvailable: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        publicKey: PublicKey,
        keySource: KeySource,
        fingerprint: String,
        isAvailable: Bool = true
    ) {
        self.id = id
        self.name = name
        self.publicKey = publicKey
        self.keySource = keySource
        self.fingerprint = fingerprint
        self.isAvailable = isAvailable
    }
}

// MARK: - Key Source

public enum KeySource: String, Codable {
    case secureEnclave = "secure_enclave"
    case passkey = "passkey"
    case ledger = "ledger"
    case trezor = "trezor"
    case coldcard = "coldcard"
    case yubikey = "yubikey"
    case guardian = "guardian"
    case software = "software"

    public var requiresHardware: Bool {
        switch self {
        case .ledger, .trezor, .coldcard, .yubikey:
            return true
        default:
            return false
        }
    }

    public var isExternal: Bool {
        switch self {
        case .secureEnclave, .passkey, .software:
            return false
        default:
            return true
        }
    }
}

// MARK: - Public Key

public struct PublicKey: Codable, Equatable {
    public let hex: String
    public let xpub: String
    public let derivationPath: String

    public init(hex: String, xpub: String, derivationPath: String) {
        self.hex = hex
        self.xpub = xpub
        self.derivationPath = derivationPath
    }

    public var data: Data? {
        return Data(hexString: hex)
    }
}

// MARK: - Balance

public struct Balance: Codable, Equatable {
    public let confirmed: Satoshi
    public let unconfirmed: Satoshi
    public let immature: Satoshi

    public init(
        confirmed: Satoshi = 0,
        unconfirmed: Satoshi = 0,
        immature: Satoshi = 0
    ) {
        self.confirmed = confirmed
        self.unconfirmed = unconfirmed
        self.immature = immature
    }

    public var total: Satoshi {
        return confirmed + unconfirmed
    }

    public var available: Satoshi {
        return confirmed
    }

    public static let zero = Balance()
}

// MARK: - Bitcoin Units

public typealias Satoshi = Int64

public extension Satoshi {
    var btc: Decimal {
        return Decimal(self) / 100_000_000
    }

    var mbtc: Decimal {
        return Decimal(self) / 100_000
    }

    var usd: Decimal? {
        // Would need real exchange rate
        return nil
    }

    static func fromBTC(_ btc: Decimal) -> Satoshi {
        return Satoshi(truncating: (btc * 100_000_000) as NSNumber)
    }
}

// MARK: - Bitcoin Network

public enum BitcoinNetwork: String, Codable, CaseIterable {
    case mainnet = "mainnet"
    case testnet = "testnet"
    case regtest = "regtest"

    public var bech32HRP: String {
        switch self {
        case .mainnet: return "bc"
        case .testnet: return "tb"
        case .regtest: return "bcrt"
        }
    }

    public var p2pkhPrefix: UInt8 {
        switch self {
        case .mainnet: return 0x00
        case .testnet: return 0x6f
        case .regtest: return 0x6f
        }
    }

    public var p2shPrefix: UInt8 {
        switch self {
        case .mainnet: return 0x05
        case .testnet: return 0xc4
        case .regtest: return 0xc4
    }
    }
}

// MARK: - Bitcoin Script Type

public enum BitcoinScriptType: String, Codable, CaseIterable {
    case p2wsh = "p2wsh"           // Native SegWit multisig
    case p2shP2wsh = "p2sh-p2wsh"  // Nested SegWit
    case p2tr = "p2tr"             // Taproot

    public var displayName: String {
        switch self {
        case .p2wsh: return "Native SegWit"
        case .p2shP2wsh: return "Nested SegWit"
        case .p2tr: return "Taproot"
        }
    }
}

// MARK: - Derivation Path

public struct DerivationPath: Codable, Equatable {
    public let purpose: UInt32
    public let coinType: UInt32
    public let account: UInt32
    public let change: UInt32

    public init(
        purpose: UInt32 = 48,    // BIP48 for multisig
        coinType: UInt32 = 0,    // Bitcoin
        account: UInt32 = 0,
        change: UInt32 = 0
    ) {
        self.purpose = purpose
        self.coinType = coinType
        self.account = account
        self.change = change
    }

    public var string: String {
        return "m/\(purpose)'/\(coinType)'/\(account)'/\(change)'"
    }

    public static let `default` = DerivationPath()
}

// MARK: - Wallet Metadata

public struct WalletMetadata: Codable, Equatable {
    public var color: String?
    public var icon: String?
    public var tags: [String]
    public var notes: String?
    public var lastBackup: Date?
    public var customData: [String: String]

    public init(
        color: String? = nil,
        icon: String? = nil,
        tags: [String] = [],
        notes: String? = nil,
        lastBackup: Date? = nil,
        customData: [String: String] = [:]
    ) {
        self.color = color
        self.icon = icon
        self.tags = tags
        self.notes = notes
        self.lastBackup = lastBackup
        self.customData = customData
    }
}

// MARK: - Wallet Status

extension Wallet {
    public enum Status {
        case active
        case syncing
        case offline
        case locked
        case compromised

        public var color: String {
            switch self {
            case .active: return "green"
            case .syncing: return "orange"
            case .offline: return "gray"
            case .locked: return "yellow"
            case .compromised: return "red"
            }
        }
    }

    public var status: Status {
        // Logic to determine wallet status
        if !multisigConfig.cosigners.allSatisfy({ $0.isAvailable }) {
            return .locked
        }
        return .active
    }

    public var availableSigners: Int {
        return multisigConfig.cosigners.filter { $0.isAvailable }.count
    }

    public var canSign: Bool {
        return availableSigners >= multisigConfig.requiredSignatures
    }
}

// MARK: - Helper Extensions

extension Data {
    init?(hexString: String) {
        var hex = hexString
        if hex.hasPrefix("0x") {
            hex = String(hex.dropFirst(2))
        }

        guard hex.count % 2 == 0 else { return nil }

        var data = Data()
        var index = hex.startIndex

        while index < hex.endIndex {
            let nextIndex = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<nextIndex], radix: 16) else {
                return nil
            }
            data.append(byte)
            index = nextIndex
        }

        self = data
    }
}