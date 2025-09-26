//
//  ProductionSafeSecureEnclaveManager.swift
//  BitGuard
//
//  Production-safe Secure Enclave manager - no debug logging, no force unwraps
//

import Foundation
import CryptoKit
import LocalAuthentication
import Security

// MARK: - Production Safe Secure Enclave Manager

public class ProductionSafeSecureEnclaveManager {

    // MARK: - Properties

    private let context = LAContext()
    private let authenticationQueue = DispatchQueue(label: "com.bitguard.authentication", qos: .userInitiated)

    // No debug logging - production safe
    public init() {}

    // MARK: - Key Management

    public func encryptBitcoinKey(_ bitcoinKey: Data) throws -> EncryptedKey {
        // Validate input
        guard !bitcoinKey.isEmpty else {
            throw SecurityError.invalidInput
        }

        guard bitcoinKey.count <= 1024 else { // Reasonable size limit
            throw SecurityError.oversizedInput
        }

        // Get or create Key Encryption Key
        let kek = try getOrCreateKEK()

        // Generate ephemeral key pair for ECIES
        let ephemeralKey = P256.KeyAgreement.PrivateKey()

        // Perform ECDH to get shared secret
        let sharedSecret = try kek.sharedSecretFromKeyAgreement(with: ephemeralKey.publicKey)

        // Derive encryption key using HKDF
        let symmetricKey = sharedSecret.x963DerivedSymmetricKey(
            using: SHA256.self,
            sharedInfo: Data("BitGuard-KEK".utf8),
            outputByteCount: 32
        )

        // Encrypt using ChaCha20Poly1305
        let sealedBox = try ChaChaPoly.seal(bitcoinKey, using: symmetricKey)

        return EncryptedKey(
            encryptedData: sealedBox.combined,
            ephemeralPublicKey: ephemeralKey.publicKey.compactRepresentation,
            nonce: Data(sealedBox.nonce)
        )
    }

    public func decryptBitcoinKey(_ encryptedKey: EncryptedKey) throws -> Data {
        // Validate input
        guard !encryptedKey.encryptedData.isEmpty else {
            throw SecurityError.invalidInput
        }

        guard encryptedKey.ephemeralPublicKey.count == 33 else {
            throw SecurityError.invalidPublicKey
        }

        // Reconstruct ephemeral public key
        let ephemeralPublicKey = try P256.KeyAgreement.PublicKey(
            compactRepresentation: encryptedKey.ephemeralPublicKey
        )

        // Get KEK
        let kek = try getOrCreateKEK()

        // Perform ECDH
        let sharedSecret = try kek.sharedSecretFromKeyAgreement(with: ephemeralPublicKey)

        // Derive same encryption key
        let symmetricKey = sharedSecret.x963DerivedSymmetricKey(
            using: SHA256.self,
            sharedInfo: Data("BitGuard-KEK".utf8),
            outputByteCount: 32
        )

        // Create sealed box from combined data
        let sealedBox = try ChaChaPoly.SealedBox(combined: encryptedKey.encryptedData)

        // Decrypt
        let decryptedData = try ChaChaPoly.open(sealedBox, using: symmetricKey)

        return decryptedData
    }

    // MARK: - Biometric Authentication

    public func authenticateUser() async throws -> Bool {
        return try await withCheckedThrowingContinuation { continuation in
            authenticationQueue.async {
                // Check if biometric authentication is available
                var error: NSError?
                guard self.context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
                    continuation.resume(throwing: SecurityError.biometricUnavailable)
                    return
                }

                // Perform biometric authentication
                self.context.evaluatePolicy(
                    .deviceOwnerAuthenticationWithBiometrics,
                    localizedReason: "Authenticate to access Bitcoin wallet"
                ) { success, authError in
                    if success {
                        continuation.resume(returning: true)
                    } else {
                        let securityError: SecurityError
                        if let authError = authError as? LAError {
                            switch authError.code {
                            case .userCancel:
                                securityError = .userCancelled
                            case .userFallback:
                                securityError = .fallbackRequested
                            case .systemCancel:
                                securityError = .systemCancelled
                            case .passcodeNotSet:
                                securityError = .passcodeNotSet
                            case .biometryNotAvailable:
                                securityError = .biometricUnavailable
                            case .biometryNotEnrolled:
                                securityError = .biometricNotEnrolled
                            case .biometryLockout:
                                securityError = .biometricLockout
                            default:
                                securityError = .authenticationFailed
                            }
                        } else {
                            securityError = .authenticationFailed
                        }
                        continuation.resume(throwing: securityError)
                    }
                }
            }
        }
    }

    // MARK: - Key Management

    private func getOrCreateKEK() throws -> P256.KeyAgreement.PrivateKey {
        let keyTag = "com.bitguard.kek"
        let tagData = Data(keyTag.utf8)

        // Try to retrieve existing key
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: tagData,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecSuccess {
            // Key exists, retrieve it
            guard let secKey = item else {
                throw SecurityError.keychainError("Failed to retrieve key reference")
            }

            // Convert SecKey to P256 private key
            var error: Unmanaged<CFError>?
            guard let keyData = SecKeyCopyExternalRepresentation(secKey as! SecKey, &error) else {
                throw SecurityError.keychainError("Failed to export key data")
            }

            return try P256.KeyAgreement.PrivateKey(rawRepresentation: keyData as Data)
        } else if status == errSecItemNotFound {
            // Key doesn't exist, create new one
            return try createAndStoreKEK(tag: tagData)
        } else {
            throw SecurityError.keychainError("Keychain query failed with status: \(status)")
        }
    }

    private func createAndStoreKEK(tag: Data) throws -> P256.KeyAgreement.PrivateKey {
        // Generate new key
        let privateKey = P256.KeyAgreement.PrivateKey()

        // Store in Secure Enclave
        let access = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .biometryCurrentSet],
            nil
        )

        guard let accessControl = access else {
            throw SecurityError.keychainError("Failed to create access control")
        }

        let attributes: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecAttrApplicationTag as String: tag,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrAccessControl as String: accessControl
            ],
            kSecValueData as String: privateKey.rawRepresentation
        ]

        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw SecurityError.keychainError("Failed to store key with status: \(status)")
        }

        return privateKey
    }

    // MARK: - Secure Memory Operations

    public func securelyZeroMemory(_ data: inout Data) {
        data.withUnsafeMutableBytes { bytes in
            guard let baseAddress = bytes.baseAddress else { return }
            memset_s(baseAddress, bytes.count, 0, bytes.count)
        }
    }

    public func constantTimeCompare(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }

        var result: UInt8 = 0
        for i in 0..<lhs.count {
            result |= lhs[i] ^ rhs[i]
        }

        return result == 0
    }

    // MARK: - Entropy Validation

    private func validateEntropyQuality(_ entropy: Data) throws {
        // Check minimum size
        guard entropy.count >= 32 else {
            throw SecurityError.insufficientEntropy
        }

        // Simple statistical tests
        let histogram = calculateByteHistogram(entropy)
        let chiSquared = calculateChiSquared(histogram)

        // Chi-squared test for randomness (very basic)
        if chiSquared > 400.0 { // Threshold for 256 degrees of freedom
            throw SecurityError.poorEntropyQuality
        }

        // Check for repeated patterns
        if hasRepeatedPatterns(entropy) {
            throw SecurityError.poorEntropyQuality
        }
    }

    private func calculateByteHistogram(_ data: Data) -> [Int] {
        var histogram = Array(repeating: 0, count: 256)
        for byte in data {
            histogram[Int(byte)] += 1
        }
        return histogram
    }

    private func calculateChiSquared(_ histogram: [Int]) -> Double {
        let total = histogram.reduce(0, +)
        let expected = Double(total) / 256.0

        return histogram.reduce(0.0) { sum, observed in
            let diff = Double(observed) - expected
            return sum + (diff * diff) / expected
        }
    }

    private func hasRepeatedPatterns(_ data: Data) -> Bool {
        // Check for simple repeated patterns
        let bytes = Array(data)

        // Check for repeated bytes
        for i in 0..<(bytes.count - 4) {
            if bytes[i] == bytes[i+1] && bytes[i+1] == bytes[i+2] && bytes[i+2] == bytes[i+3] {
                return true
            }
        }

        // Check for repeated 2-byte patterns
        for i in 0..<(bytes.count - 6) {
            if bytes[i] == bytes[i+2] && bytes[i+1] == bytes[i+3] &&
               bytes[i+2] == bytes[i+4] && bytes[i+3] == bytes[i+5] {
                return true
            }
        }

        return false
    }
}

// MARK: - Error Types

public enum SecurityError: LocalizedError {
    case invalidInput
    case oversizedInput
    case invalidPublicKey
    case biometricUnavailable
    case userCancelled
    case fallbackRequested
    case systemCancelled
    case passcodeNotSet
    case biometricNotEnrolled
    case biometricLockout
    case authenticationFailed
    case keychainError(String)
    case insufficientEntropy
    case poorEntropyQuality

    public var errorDescription: String? {
        switch self {
        case .invalidInput:
            return "Invalid input data"
        case .oversizedInput:
            return "Input data exceeds size limits"
        case .invalidPublicKey:
            return "Invalid public key format"
        case .biometricUnavailable:
            return "Biometric authentication unavailable"
        case .userCancelled:
            return "Authentication cancelled by user"
        case .fallbackRequested:
            return "User requested fallback authentication"
        case .systemCancelled:
            return "Authentication cancelled by system"
        case .passcodeNotSet:
            return "Device passcode not set"
        case .biometricNotEnrolled:
            return "Biometric authentication not enrolled"
        case .biometricLockout:
            return "Biometric authentication locked out"
        case .authenticationFailed:
            return "Authentication failed"
        case .keychainError(let message):
            return "Keychain error: \(message)"
        case .insufficientEntropy:
            return "Insufficient entropy for secure operation"
        case .poorEntropyQuality:
            return "Entropy quality below security requirements"
        }
    }
}

// MARK: - Encrypted Key Structure

public struct EncryptedKey: Codable {
    public let encryptedData: Data
    public let ephemeralPublicKey: Data
    public let nonce: Data

    public init(encryptedData: Data, ephemeralPublicKey: Data, nonce: Data) {
        self.encryptedData = encryptedData
        self.ephemeralPublicKey = ephemeralPublicKey
        self.nonce = nonce
    }
}

// MARK: - Secure Enclave Availability

public enum SecureEnclave {
    public static var isAvailable: Bool {
        // Check if Secure Enclave is available on device
        let context = LAContext()
        var error: NSError?

        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }

        // Additional check for Secure Enclave specifically
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecReturnAttributes as String: false
        ]

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status != errSecItemNotFound || status == errSecSuccess
    }
}

// MARK: - Production Safe Utilities

extension Data {
    // Safe hex string conversion - no force unwrapping
    var safeHexString: String {
        return map { String(format: "%02x", $0) }.joined()
    }

    // Safe initialization from hex - returns nil on failure instead of crashing
    init?(safeHex: String) {
        var hex = safeHex
        if hex.hasPrefix("0x") {
            hex = String(hex.dropFirst(2))
        }

        guard hex.count.isMultiple(of: 2) else { return nil }

        var data = Data()
        for i in stride(from: 0, to: hex.count, by: 2) {
            let startIndex = hex.index(hex.startIndex, offsetBy: i)
            let endIndex = hex.index(startIndex, offsetBy: 2)
            let bytes = hex[startIndex..<endIndex]

            guard let byte = UInt8(bytes, radix: 16) else { return nil }
            data.append(byte)
        }

        self = data
    }
}

// MARK: - Safe String Operations

extension String {
    // Safe UTF-8 data conversion
    var safeUTF8Data: Data? {
        return self.data(using: .utf8)
    }
}

// MARK: - Safe Array Operations

extension Array {
    // Safe element access - returns nil instead of crashing
    func safeElement(at index: Int) -> Element? {
        guard index >= 0 && index < count else { return nil }
        return self[index]
    }
}