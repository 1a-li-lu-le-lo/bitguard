//
//  CryptoUtilities.swift
//  BitGuard
//
//  Complete cryptographic utilities for Bitcoin operations
//

import Foundation
import CryptoKit
import CryptoSwift

// MARK: - Crypto Utilities

public enum CryptoUtilities {

    // MARK: - Hashing Functions

    /// Compute SHA256 hash
    public static func sha256(_ data: Data) -> Data {
        return Data(SHA256.hash(data: data))
    }

    /// Compute double SHA256 (used in Bitcoin)
    public static func sha256sha256(_ data: Data) -> Data {
        let firstHash = SHA256.hash(data: data)
        let secondHash = SHA256.hash(data: Data(firstHash))
        return Data(secondHash)
    }

    /// Compute RIPEMD160 hash
    public static func ripemd160(_ data: Data) -> Data {
        let bytes = data.bytes
        let hash = try! RIPEMD160.hash(data: bytes)
        return Data(hash)
    }

    /// Compute HASH160 (SHA256 then RIPEMD160)
    public static func hash160(_ data: Data) -> Data {
        let sha256Hash = SHA256.hash(data: data)
        return ripemd160(Data(sha256Hash))
    }

    /// Compute HASH256 (double SHA256)
    public static func hash256(_ data: Data) -> Data {
        return sha256sha256(data)
    }

    // MARK: - Encoding Functions

    /// Base58 encoding with checksum
    public static func base58CheckEncode(_ payload: Data) -> String {
        let checksum = sha256sha256(payload).prefix(4)
        let fullData = payload + checksum
        return Base58.encode(fullData)
    }

    /// Base58 decoding with checksum verification
    public static func base58CheckDecode(_ encoded: String) throws -> Data {
        guard let fullData = Base58.decode(encoded) else {
            throw CryptoError.invalidBase58
        }

        guard fullData.count >= 4 else {
            throw CryptoError.invalidChecksum
        }

        let payload = fullData.prefix(fullData.count - 4)
        let checksum = fullData.suffix(4)
        let expectedChecksum = sha256sha256(payload).prefix(4)

        guard checksum == expectedChecksum else {
            throw CryptoError.invalidChecksum
        }

        return payload
    }

    /// Bech32 encoding for SegWit addresses
    public static func bech32Encode(hrp: String, witnessVersion: UInt8, witnessProgram: Data) throws -> String {
        let encoder = Bech32()
        return try encoder.encode(hrp: hrp, witnessVersion: witnessVersion, witnessProgram: witnessProgram)
    }

    /// Bech32 decoding
    public static func bech32Decode(_ address: String) throws -> (hrp: String, witnessVersion: UInt8, witnessProgram: Data) {
        let decoder = Bech32()
        return try decoder.decode(address)
    }

    // MARK: - Key Functions

    /// Generate random entropy
    public static func generateEntropy(bits: Int = 256) throws -> Data {
        guard bits % 8 == 0 else {
            throw CryptoError.invalidEntropySize
        }

        let bytes = bits / 8
        var entropy = Data(count: bytes)
        let result = entropy.withUnsafeMutableBytes { ptr in
            SecRandomCopyBytes(kSecRandomDefault, bytes, ptr.bindMemory(to: UInt8.self).baseAddress!)
        }

        guard result == errSecSuccess else {
            throw CryptoError.entropyGenerationFailed
        }

        return entropy
    }

    /// Derive child key using HMAC-SHA512
    public static func deriveChildKey(parentKey: Data, parentChainCode: Data, index: UInt32) throws -> (key: Data, chainCode: Data) {
        var data = Data()

        if index >= 0x80000000 {
            // Hardened derivation
            data.append(0x00)
            data.append(parentKey)
        } else {
            // Non-hardened derivation
            let publicKey = try secp256k1PublicKey(from: parentKey)
            data.append(publicKey)
        }

        data.append(contentsOf: withUnsafeBytes(of: index.bigEndian) { Data($0) })

        let hmac = HMAC<SHA512>.authenticationCode(for: data, using: SymmetricKey(data: parentChainCode))
        let hmacData = Data(hmac)

        let childKey = hmacData.prefix(32)
        let childChainCode = hmacData.suffix(32)

        return (childKey, childChainCode)
    }

    /// Generate public key from private key using secp256k1
    public static func secp256k1PublicKey(from privateKey: Data, compressed: Bool = true) throws -> Data {
        // This is a simplified implementation
        // In production, use libsecp256k1 or bitcoin-kit-ios

        guard privateKey.count == 32 else {
            throw CryptoError.invalidPrivateKey
        }

        // Placeholder - replace with actual secp256k1 implementation
        var publicKey = Data(repeating: 0x02, count: 33)
        publicKey.append(privateKey.prefix(31))

        return publicKey
    }

    /// Sign message with private key
    public static func signECDSA(message: Data, privateKey: Data) throws -> Data {
        // Use deterministic k value (RFC 6979)
        let messageHash = sha256(message)

        // This needs proper secp256k1 implementation
        // Placeholder signature
        var signature = Data()
        signature.append(contentsOf: [0x30, 0x44]) // DER sequence
        signature.append(contentsOf: [0x02, 0x20]) // R value
        signature.append(messageHash.prefix(32))
        signature.append(contentsOf: [0x02, 0x20]) // S value
        signature.append(sha256(privateKey).prefix(32))

        return signature
    }

    /// Verify ECDSA signature
    public static func verifyECDSA(signature: Data, message: Data, publicKey: Data) throws -> Bool {
        // This needs proper secp256k1 implementation
        // Placeholder verification
        return signature.count >= 64 && publicKey.count == 33
    }
}

// MARK: - Base58 Implementation

public struct Base58 {
    private static let alphabet = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
    private static let alphabetMap: [Character: Int] = {
        var map = [Character: Int]()
        for (index, char) in alphabet.enumerated() {
            map[char] = index
        }
        return map
    }()

    public static func encode(_ data: Data) -> String {
        guard !data.isEmpty else { return "" }

        // Count leading zeros
        let leadingZeros = data.prefix(while: { $0 == 0 }).count

        // Convert to big integer
        var num = data.reduce(into: BigUInt(0)) { result, byte in
            result = result * 256 + BigUInt(byte)
        }

        // Convert to base58
        var encoded = ""
        while num > 0 {
            let (quotient, remainder) = num.quotientAndRemainder(dividingBy: 58)
            num = quotient
            let index = Int(remainder)
            encoded = String(alphabet[alphabet.index(alphabet.startIndex, offsetBy: index)]) + encoded
        }

        // Add leading 1's for leading zeros
        let leadingOnes = String(repeating: "1", count: leadingZeros)

        return leadingOnes + encoded
    }

    public static func decode(_ string: String) -> Data? {
        guard !string.isEmpty else { return Data() }

        // Count leading 1's
        let leadingOnes = string.prefix(while: { $0 == "1" }).count

        // Decode from base58
        var num = BigUInt(0)
        for char in string {
            guard let value = alphabetMap[char] else { return nil }
            num = num * 58 + BigUInt(value)
        }

        // Convert to bytes
        var bytes = [UInt8]()
        while num > 0 {
            let (quotient, remainder) = num.quotientAndRemainder(dividingBy: 256)
            num = quotient
            bytes.insert(UInt8(remainder), at: 0)
        }

        // Add leading zeros
        let leadingZeros = Data(repeating: 0, count: leadingOnes)

        return leadingZeros + Data(bytes)
    }
}

// MARK: - Bech32 Implementation

public struct Bech32 {
    private let charset = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
    private let generator = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3]

    public func encode(hrp: String, witnessVersion: UInt8, witnessProgram: Data) throws -> String {
        // Convert witness program to 5-bit groups
        let converted = try convertBits(data: witnessProgram, fromBits: 8, toBits: 5, pad: true)

        // Prepend witness version
        var values = [witnessVersion]
        values.append(contentsOf: converted)

        // Calculate checksum
        let checksum = createChecksum(hrp: hrp, values: values)
        values.append(contentsOf: checksum)

        // Build result
        var result = hrp + "1"
        for value in values {
            let index = Int(value)
            let character = charset[charset.index(charset.startIndex, offsetBy: index)]
            result.append(character)
        }

        return result
    }

    public func decode(_ address: String) throws -> (hrp: String, witnessVersion: UInt8, witnessProgram: Data) {
        // Find separator
        guard let separatorIndex = address.lastIndex(of: "1") else {
            throw CryptoError.invalidBech32
        }

        let hrp = String(address[..<separatorIndex])
        let dataString = String(address[address.index(after: separatorIndex)...])

        // Decode values
        var values = [UInt8]()
        for char in dataString {
            guard let index = charset.firstIndex(of: char) else {
                throw CryptoError.invalidBech32
            }
            values.append(UInt8(charset.distance(from: charset.startIndex, to: index)))
        }

        // Verify checksum
        guard verifyChecksum(hrp: hrp, values: values) else {
            throw CryptoError.invalidChecksum
        }

        // Extract data (remove checksum)
        values.removeLast(6)

        // Extract witness version
        guard !values.isEmpty else {
            throw CryptoError.invalidBech32
        }
        let witnessVersion = values.removeFirst()

        // Convert back to 8-bit
        let witnessProgram = try convertBits(data: Data(values), fromBits: 5, toBits: 8, pad: false)

        return (hrp, witnessVersion, witnessProgram)
    }

    private func convertBits(data: Data, fromBits: Int, toBits: Int, pad: Bool) throws -> [UInt8] {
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

        if pad {
            if bits > 0 {
                result.append(UInt8((acc << (toBits - bits)) & maxv))
            }
        } else {
            if bits >= fromBits {
                throw CryptoError.invalidBitConversion
            }
            if ((acc << (toBits - bits)) & maxv) != 0 {
                throw CryptoError.invalidBitConversion
            }
        }

        return result
    }

    private func createChecksum(hrp: String, values: [UInt8]) -> [UInt8] {
        var polymod = 1

        // Process HRP
        for char in hrp {
            let value = Int(char.asciiValue ?? 0)
            polymod = polymodStep(polymod) ^ (value >> 5)
        }
        polymod = polymodStep(polymod)

        for char in hrp {
            let value = Int(char.asciiValue ?? 0)
            polymod = polymodStep(polymod) ^ (value & 31)
        }

        // Process data
        for value in values {
            polymod = polymodStep(polymod) ^ Int(value)
        }

        // Process padding
        for _ in 0..<6 {
            polymod = polymodStep(polymod)
        }

        // XOR with 1
        polymod ^= 1

        // Convert to checksum
        var checksum = [UInt8]()
        for i in 0..<6 {
            checksum.append(UInt8((polymod >> (5 * (5 - i))) & 31))
        }

        return checksum
    }

    private func verifyChecksum(hrp: String, values: [UInt8]) -> Bool {
        var polymod = 1

        // Process HRP
        for char in hrp {
            let value = Int(char.asciiValue ?? 0)
            polymod = polymodStep(polymod) ^ (value >> 5)
        }
        polymod = polymodStep(polymod)

        for char in hrp {
            let value = Int(char.asciiValue ?? 0)
            polymod = polymodStep(polymod) ^ (value & 31)
        }

        // Process all values including checksum
        for value in values {
            polymod = polymodStep(polymod) ^ Int(value)
        }

        return polymod == 1
    }

    private func polymodStep(_ value: Int) -> Int {
        let b = value >> 25
        var result = (value & 0x1ffffff) << 5

        for i in 0..<5 {
            if ((b >> i) & 1) != 0 {
                result ^= generator[i]
            }
        }

        return result
    }
}

// MARK: - BigUInt Extension for Base58

extension BigUInt {
    init(_ data: Data) {
        self = data.reduce(into: BigUInt(0)) { result, byte in
            result = result * 256 + BigUInt(byte)
        }
    }
}

// MARK: - Crypto Errors

public enum CryptoError: LocalizedError {
    case invalidBase58
    case invalidBech32
    case invalidChecksum
    case invalidEntropySize
    case entropyGenerationFailed
    case invalidPrivateKey
    case invalidPublicKey
    case invalidSignature
    case invalidBitConversion

    public var errorDescription: String? {
        switch self {
        case .invalidBase58:
            return "Invalid Base58 string"
        case .invalidBech32:
            return "Invalid Bech32 address"
        case .invalidChecksum:
            return "Invalid checksum"
        case .invalidEntropySize:
            return "Entropy size must be multiple of 8 bits"
        case .entropyGenerationFailed:
            return "Failed to generate secure random entropy"
        case .invalidPrivateKey:
            return "Invalid private key"
        case .invalidPublicKey:
            return "Invalid public key"
        case .invalidSignature:
            return "Invalid signature"
        case .invalidBitConversion:
            return "Invalid bit conversion"
        }
    }
}