//
//  BitcoinAddress.swift
//  BitGuard
//
//  Bitcoin address entity with HD derivation support.
//

import Foundation
import CryptoKit

// MARK: - Bitcoin Address Entity

public struct BitcoinAddress: Identifiable, Codable, Equatable {
    public let id: UUID
    public let walletId: UUID
    public let address: String
    public let type: AddressType
    public let derivationPath: String
    public let index: UInt32
    public let isChange: Bool
    public let publicKey: String?
    public let redeemScript: Data?
    public let witnessScript: Data?
    public let label: String?
    public let createdAt: Date
    public var usedAt: Date?
    public var balance: Balance
    public var transactionCount: Int
    public var isUsed: Bool

    public init(
        id: UUID = UUID(),
        walletId: UUID,
        address: String,
        type: AddressType,
        derivationPath: String,
        index: UInt32,
        isChange: Bool = false,
        publicKey: String? = nil,
        redeemScript: Data? = nil,
        witnessScript: Data? = nil,
        label: String? = nil,
        createdAt: Date = Date(),
        usedAt: Date? = nil,
        balance: Balance = .zero,
        transactionCount: Int = 0,
        isUsed: Bool = false
    ) {
        self.id = id
        self.walletId = walletId
        self.address = address
        self.type = type
        self.derivationPath = derivationPath
        self.index = index
        self.isChange = isChange
        self.publicKey = publicKey
        self.redeemScript = redeemScript
        self.witnessScript = witnessScript
        self.label = label
        self.createdAt = createdAt
        self.usedAt = usedAt
        self.balance = balance
        self.transactionCount = transactionCount
        self.isUsed = isUsed
    }
}

// MARK: - Address Type

public enum AddressType: String, Codable, CaseIterable {
    case p2pkh = "p2pkh"        // Legacy (1...)
    case p2sh = "p2sh"          // Pay to Script Hash (3...)
    case p2wpkh = "p2wpkh"      // Native SegWit (bc1q...)
    case p2wsh = "p2wsh"        // Native SegWit Script (bc1q...)
    case p2tr = "p2tr"          // Taproot (bc1p...)

    public var displayName: String {
        switch self {
        case .p2pkh: return "Legacy"
        case .p2sh: return "Nested SegWit"
        case .p2wpkh: return "Native SegWit"
        case .p2wsh: return "Native SegWit Multisig"
        case .p2tr: return "Taproot"
        }
    }

    public var isSegwit: Bool {
        switch self {
        case .p2wpkh, .p2wsh, .p2tr:
            return true
        case .p2pkh, .p2sh:
            return false
        }
    }

    public var estimatedSize: Int {
        switch self {
        case .p2pkh: return 148
        case .p2sh: return 91
        case .p2wpkh: return 68
        case .p2wsh: return 104
        case .p2tr: return 58
        }
    }
}

// MARK: - Address Generator

public class BitcoinAddressGenerator {

    private let network: BitcoinNetwork
    private let scriptBuilder: MultisigScriptBuilder

    public init(network: BitcoinNetwork) {
        self.network = network
        self.scriptBuilder = MultisigScriptBuilder()
    }

    // MARK: - Generate Single Signature Address

    public func generateAddress(
        publicKey: Data,
        type: AddressType
    ) throws -> String {
        switch type {
        case .p2pkh:
            return try generateP2PKH(publicKey: publicKey)
        case .p2wpkh:
            return try generateP2WPKH(publicKey: publicKey)
        case .p2sh:
            throw AddressError.unsupportedType
        case .p2wsh:
            throw AddressError.requiresMultisig
        case .p2tr:
            return try generateP2TR(publicKey: publicKey)
        }
    }

    // MARK: - Generate Multisig Address

    public func generateMultisigAddress(
        config: MultisigConfig,
        index: UInt32,
        isChange: Bool
    ) throws -> BitcoinAddress {
        let derivationPath = buildDerivationPath(
            base: config.derivationPath,
            change: isChange ? 1 : 0,
            index: index
        )

        let address = try scriptBuilder.generateAddress(
            config: config,
            network: network
        )

        let redeemScript = try scriptBuilder.buildRedeemScript(config: config)
        let witnessScript = scriptBuilder.generateWitnessScriptHash(
            redeemScript: redeemScript
        )

        return BitcoinAddress(
            walletId: UUID(),  // Would be set by caller
            address: address,
            type: config.scriptType == .p2wsh ? .p2wsh : .p2sh,
            derivationPath: derivationPath,
            index: index,
            isChange: isChange,
            redeemScript: redeemScript,
            witnessScript: witnessScript
        )
    }

    // MARK: - HD Address Generation

    public func generateHDAddresses(
        xpub: String,
        type: AddressType,
        startIndex: UInt32 = 0,
        count: Int = 20,
        isChange: Bool = false
    ) throws -> [BitcoinAddress] {
        var addresses: [BitcoinAddress] = []

        for i in 0..<count {
            let index = startIndex + UInt32(i)
            let publicKey = try derivePublicKey(
                xpub: xpub,
                change: isChange ? 1 : 0,
                index: index
            )

            let address = try generateAddress(
                publicKey: publicKey,
                type: type
            )

            let derivationPath = "m/\(isChange ? 1 : 0)/\(index)"

            addresses.append(
                BitcoinAddress(
                    walletId: UUID(),
                    address: address,
                    type: type,
                    derivationPath: derivationPath,
                    index: index,
                    isChange: isChange,
                    publicKey: publicKey.hexString
                )
            )
        }

        return addresses
    }

    // MARK: - Private Methods

    private func generateP2PKH(publicKey: Data) throws -> String {
        let hash = hash160(publicKey)
        var data = Data([network.p2pkhPrefix])
        data.append(hash)

        return base58Check(data)
    }

    private func generateP2WPKH(publicKey: Data) throws -> String {
        let hash = hash160(publicKey)
        return try bech32Encode(
            hrp: network.bech32HRP,
            version: 0,
            program: hash
        )
    }

    private func generateP2TR(publicKey: Data) throws -> String {
        // Taproot uses x-only pubkey (32 bytes)
        let xOnlyPubkey = publicKey.count == 33 ? publicKey.dropFirst() : publicKey

        return try bech32Encode(
            hrp: network.bech32HRP,
            version: 1,
            program: xOnlyPubkey
        )
    }

    private func hash160(_ data: Data) -> Data {
        let sha256Hash = SHA256.hash(data: data)
        // In production, use proper RIPEMD160
        return Data(sha256Hash).prefix(20)
    }

    private func base58Check(_ data: Data) -> String {
        let checksum = Data(SHA256.hash(data: SHA256.hash(data: data).data).prefix(4))
        var fullData = data
        fullData.append(checksum)

        // In production, use proper Base58 encoding
        return fullData.base64EncodedString()  // Placeholder
    }

    private func bech32Encode(hrp: String, version: UInt8, program: Data) throws -> String {
        // In production, use proper Bech32 encoding
        var data = Data([version])
        data.append(program)

        return "\(hrp)1" + data.base64EncodedString()  // Placeholder
    }

    private func derivePublicKey(xpub: String, change: UInt32, index: UInt32) throws -> Data {
        // In production, implement proper HD key derivation
        // This is a placeholder
        var hasher = SHA256()
        hasher.update(data: xpub.data(using: .utf8)!)
        hasher.update(data: withUnsafeBytes(of: change) { Data($0) })
        hasher.update(data: withUnsafeBytes(of: index) { Data($0) })
        return Data(hasher.finalize())
    }

    private func buildDerivationPath(base: String, change: UInt32, index: UInt32) -> String {
        return "\(base)/\(change)/\(index)"
    }
}

// MARK: - Address Validator

public class BitcoinAddressValidator {

    public static func validate(_ address: String, network: BitcoinNetwork) -> Bool {
        // Check if it's a valid Bech32 address
        if address.starts(with: network.bech32HRP) {
            return validateBech32(address, hrp: network.bech32HRP)
        }

        // Check if it's a valid Base58 address
        if address.starts(with: "1") || address.starts(with: "3") {
            return validateBase58(address, network: network)
        }

        // Check testnet addresses
        if network == .testnet {
            if address.starts(with: "m") || address.starts(with: "n") || address.starts(with: "2") {
                return validateBase58(address, network: network)
            }
        }

        return false
    }

    private static func validateBech32(_ address: String, hrp: String) -> Bool {
        // Simplified Bech32 validation
        // In production, implement full Bech32 validation
        guard address.starts(with: hrp + "1") else { return false }
        guard address.count >= 42 && address.count <= 90 else { return false }

        // Check allowed characters
        let allowed = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
        let addressPart = address.dropFirst(hrp.count + 1)
        return addressPart.allSatisfy { allowed.contains($0) }
    }

    private static func validateBase58(_ address: String, network: BitcoinNetwork) -> Bool {
        // Simplified Base58 validation
        // In production, implement full Base58Check validation
        guard address.count >= 26 && address.count <= 35 else { return false }

        // Check allowed characters
        let allowed = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
        return address.allSatisfy { allowed.contains($0) }
    }

    public static func detectType(_ address: String) -> AddressType? {
        if address.starts(with: "bc1p") || address.starts(with: "tb1p") {
            return .p2tr
        } else if address.starts(with: "bc1q") || address.starts(with: "tb1q") {
            let witnessProgram = address.dropFirst(4)
            return witnessProgram.count > 40 ? .p2wsh : .p2wpkh
        } else if address.starts(with: "3") || address.starts(with: "2") {
            return .p2sh
        } else if address.starts(with: "1") || address.starts(with: "m") || address.starts(with: "n") {
            return .p2pkh
        }
        return nil
    }
}

// MARK: - Address Manager

public class AddressManager {
    private var addresses: [UUID: [BitcoinAddress]] = [:]
    private let generator: BitcoinAddressGenerator
    private let gapLimit: Int = 20

    public init(network: BitcoinNetwork) {
        self.generator = BitcoinAddressGenerator(network: network)
    }

    public func generateNextAddress(
        for walletId: UUID,
        xpub: String,
        type: AddressType,
        isChange: Bool = false
    ) throws -> BitcoinAddress {
        let existingAddresses = addresses[walletId] ?? []
        let filteredAddresses = existingAddresses.filter { $0.isChange == isChange }

        // Find the highest index
        let highestIndex = filteredAddresses.map { $0.index }.max() ?? 0

        // Generate next address
        let newAddresses = try generator.generateHDAddresses(
            xpub: xpub,
            type: type,
            startIndex: highestIndex + 1,
            count: 1,
            isChange: isChange
        )

        guard let newAddress = newAddresses.first else {
            throw AddressError.generationFailed
        }

        // Store the address
        if addresses[walletId] == nil {
            addresses[walletId] = []
        }
        addresses[walletId]?.append(newAddress)

        return newAddress
    }

    public func getUnusedAddress(for walletId: UUID) -> BitcoinAddress? {
        return addresses[walletId]?.first { !$0.isUsed && !$0.isChange }
    }

    public func markAsUsed(_ address: BitcoinAddress) {
        if var walletAddresses = addresses[address.walletId] {
            if let index = walletAddresses.firstIndex(where: { $0.id == address.id }) {
                walletAddresses[index].isUsed = true
                walletAddresses[index].usedAt = Date()
                addresses[address.walletId] = walletAddresses
            }
        }
    }

    public func scanForGap(
        walletId: UUID,
        xpub: String,
        type: AddressType
    ) async throws {
        // Scan for address gap to find all used addresses
        var consecutiveUnused = 0
        var index: UInt32 = 0

        while consecutiveUnused < gapLimit {
            let newAddresses = try generator.generateHDAddresses(
                xpub: xpub,
                type: type,
                startIndex: index,
                count: 1,
                isChange: false
            )

            guard let address = newAddresses.first else { break }

            // Check if address is used (would check blockchain)
            let isUsed = await checkAddressUsage(address.address)

            if isUsed {
                consecutiveUnused = 0
                markAsUsed(address)
            } else {
                consecutiveUnused += 1
            }

            if addresses[walletId] == nil {
                addresses[walletId] = []
            }
            addresses[walletId]?.append(address)

            index += 1
        }
    }

    private func checkAddressUsage(_ address: String) async -> Bool {
        // In production, check blockchain for address usage
        return false
    }
}

// MARK: - Address Errors

public enum AddressError: LocalizedError {
    case unsupportedType
    case requiresMultisig
    case generationFailed
    case invalidXpub
    case invalidDerivationPath

    public var errorDescription: String? {
        switch self {
        case .unsupportedType:
            return "Unsupported address type"
        case .requiresMultisig:
            return "This address type requires multisig configuration"
        case .generationFailed:
            return "Failed to generate address"
        case .invalidXpub:
            return "Invalid extended public key"
        case .invalidDerivationPath:
            return "Invalid derivation path"
        }
    }
}

// MARK: - Helper Extensions

extension Data {
    var hexString: String {
        return map { String(format: "%02x", $0) }.joined()
    }
}