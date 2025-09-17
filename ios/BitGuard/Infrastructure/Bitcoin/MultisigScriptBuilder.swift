//
//  MultisigScriptBuilder.swift
//  BitGuard
//
//  Builds multisignature scripts for Bitcoin transactions.
//

import Foundation
import CryptoKit

enum ScriptType {
    case p2wsh  // Native SegWit (bc1...)
    case p2shP2wsh  // Nested SegWit (3...)
    case p2tr  // Taproot (bc1p...)
}

enum MultisigError: LocalizedError {
    case invalidThreshold
    case insufficientCosigners
    case invalidPublicKey
    case scriptGenerationFailed
    case invalidConfiguration

    var errorDescription: String? {
        switch self {
        case .invalidThreshold:
            return "Invalid multisig threshold (M must be <= N)"
        case .insufficientCosigners:
            return "Insufficient number of cosigners"
        case .invalidPublicKey:
            return "Invalid public key format"
        case .scriptGenerationFailed:
            return "Failed to generate multisig script"
        case .invalidConfiguration:
            return "Invalid multisig configuration"
        }
    }
}

// MARK: - Multisig Configuration

struct MultisigConfig: Codable, Equatable {
    let m: Int  // Required signatures
    let n: Int  // Total cosigners
    let cosigners: [Cosigner]
    let scriptType: ScriptType
    let derivationPath: String  // e.g., "m/48'/0'/0'/2'"

    var isValid: Bool {
        return m > 0 && m <= n && n <= 15 && cosigners.count == n
    }

    var descriptor: String {
        // Output descriptor format for compatibility
        let sortedPubkeys = cosigners
            .sorted { $0.publicKey < $1.publicKey }
            .map { $0.publicKey }
            .joined(separator: ",")

        switch scriptType {
        case .p2wsh:
            return "wsh(sortedmulti(\(m),\(sortedPubkeys)))"
        case .p2shP2wsh:
            return "sh(wsh(sortedmulti(\(m),\(sortedPubkeys))))"
        case .p2tr:
            return "tr(multi_a(\(m),\(sortedPubkeys)))"  // Taproot multisig
        }
    }
}

struct Cosigner: Codable, Equatable {
    let id: String
    let name: String
    let publicKey: String  // Hex encoded
    let xpub: String  // Extended public key
    let keyType: KeyType
    let fingerprint: String  // Master key fingerprint

    enum KeyType: String, Codable {
        case secureEnclave
        case passkey
        case hardware
        case guardian
    }
}

// MARK: - Multisig Script Builder

class MultisigScriptBuilder {

    // MARK: - Public Methods

    /// Build a multisig redeem script
    func buildRedeemScript(config: MultisigConfig) throws -> Data {
        guard config.isValid else {
            throw MultisigError.invalidConfiguration
        }

        // Sort public keys lexicographically (BIP67)
        let sortedPubkeys = try config.cosigners
            .map { try Data(hex: $0.publicKey) }
            .sorted { $0.lexicographicallyPrecedes($1) }

        // Build script: OP_M <pubkey1> ... <pubkeyN> OP_N OP_CHECKMULTISIG
        var script = Data()

        // OP_M (required signatures)
        script.append(UInt8(0x50 + config.m))  // OP_1 = 0x51, OP_2 = 0x52, etc.

        // Add public keys
        for pubkey in sortedPubkeys {
            guard pubkey.count == 33 || pubkey.count == 65 else {
                throw MultisigError.invalidPublicKey
            }
            script.append(UInt8(pubkey.count))  // Push data length
            script.append(pubkey)
        }

        // OP_N (total keys)
        script.append(UInt8(0x50 + config.n))

        // OP_CHECKMULTISIG
        script.append(0xae)

        return script
    }

    /// Generate a P2WSH address from multisig configuration
    func generateAddress(config: MultisigConfig, network: Network = .mainnet) throws -> String {
        let redeemScript = try buildRedeemScript(config: config)

        switch config.scriptType {
        case .p2wsh:
            return try generateP2WSHAddress(redeemScript: redeemScript, network: network)
        case .p2shP2wsh:
            return try generateP2SHP2WSHAddress(redeemScript: redeemScript, network: network)
        case .p2tr:
            throw MultisigError.scriptGenerationFailed  // Taproot multisig not yet implemented
        }
    }

    /// Generate witness script hash
    func generateWitnessScriptHash(redeemScript: Data) -> Data {
        return SHA256.hash(data: redeemScript).data
    }

    // MARK: - Private Methods

    private func generateP2WSHAddress(redeemScript: Data, network: Network) throws -> String {
        let scriptHash = generateWitnessScriptHash(redeemScript: redeemScript)

        // Bech32 encode
        let hrp = network == .mainnet ? "bc" : "tb"
        let version: UInt8 = 0  // Version 0 for P2WSH

        var data = Data([version])
        data.append(scriptHash)

        return try Bech32.encode(hrp: hrp, data: data)
    }

    private func generateP2SHP2WSHAddress(redeemScript: Data, network: Network) throws -> String {
        let witnessScriptHash = generateWitnessScriptHash(redeemScript: redeemScript)

        // Create witness program
        var witnessProgram = Data([0x00, 0x20])  // Version 0, 32 bytes
        witnessProgram.append(witnessScriptHash)

        // Hash160 for P2SH
        let scriptHash = hash160(witnessProgram)

        // Add network prefix
        let prefix = network == .mainnet ? Data([0x05]) : Data([0xc4])
        var addressData = prefix
        addressData.append(scriptHash)

        // Add checksum
        let checksum = SHA256.hash(data: SHA256.hash(data: addressData).data).data.prefix(4)
        addressData.append(checksum)

        return Base58.encode(addressData)
    }

    private func hash160(_ data: Data) -> Data {
        let sha256Hash = SHA256.hash(data: data)
        return RIPEMD160.hash(data: sha256Hash.data).data
    }
}

// MARK: - Bitcoin Network

enum Network {
    case mainnet
    case testnet
    case regtest

    var bech32HRP: String {
        switch self {
        case .mainnet: return "bc"
        case .testnet: return "tb"
        case .regtest: return "bcrt"
        }
    }
}

// MARK: - Helper Extensions

extension Data {
    init(hex: String) throws {
        var hex = hex
        if hex.hasPrefix("0x") {
            hex = String(hex.dropFirst(2))
        }

        guard hex.count % 2 == 0 else {
            throw MultisigError.invalidPublicKey
        }

        var data = Data()
        var index = hex.startIndex

        while index < hex.endIndex {
            let nextIndex = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<nextIndex], radix: 16) else {
                throw MultisigError.invalidPublicKey
            }
            data.append(byte)
            index = nextIndex
        }

        self = data
    }

    var hexString: String {
        return map { String(format: "%02x", $0) }.joined()
    }
}

extension Digest {
    var data: Data {
        return Data(self.makeIterator())
    }
}

// MARK: - Bech32 Encoding (Simplified)

struct Bech32 {
    static func encode(hrp: String, data: Data) throws -> String {
        // Simplified Bech32 encoding
        // In production, use a proper Bech32 library
        let converted = try convertBits(data: data, fromBits: 8, toBits: 5, pad: true)
        let checksum = createChecksum(hrp: hrp, data: converted)

        var result = hrp + "1"
        for value in converted + checksum {
            result.append(charset[Int(value)])
        }

        return result
    }

    private static let charset = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"

    private static func convertBits(data: Data, fromBits: Int, toBits: Int, pad: Bool) throws -> [UInt8] {
        var acc = 0
        var bits = 0
        var result = [UInt8]()
        let maxv = (1 << toBits) - 1

        for byte in data {
            acc = (acc << fromBits) | Int(byte)
            bits += fromBits
            while bits >= toBits {
                bits -= toBits
                result.append(UInt8((acc >> bits) & maxv))
            }
        }

        if pad && bits > 0 {
            result.append(UInt8((acc << (toBits - bits)) & maxv))
        }

        return result
    }

    private static func createChecksum(hrp: String, data: [UInt8]) -> [UInt8] {
        // Simplified checksum calculation
        // In production, implement full Bech32 checksum
        return [0, 0, 0, 0, 0, 0]  // Placeholder
    }
}

// MARK: - Base58 Encoding (Simplified)

struct Base58 {
    static func encode(_ data: Data) -> String {
        // Simplified Base58 encoding
        // In production, use a proper Base58 library
        return data.base64EncodedString()  // Placeholder
    }
}

// MARK: - RIPEMD160 (Placeholder)

struct RIPEMD160 {
    static func hash(data: Data) -> Digest {
        // In production, use a proper RIPEMD160 implementation
        // This is a placeholder using SHA256 instead
        return SHA256.hash(data: data)
    }
}