//
//  SecureEnclaveManager.swift
//  BitGuard
//
//  Secure Enclave integration for key management.
//

import Foundation
import Security
import CryptoKit
import LocalAuthentication

// MARK: - Secure Enclave Manager

public class SecureEnclaveManager {

    // MARK: - Properties

    private let keyTag = "com.bitguard.kek"
    private let laContext = LAContext()

    // MARK: - Types

    public struct EncryptedKey {
        public let encryptedData: Data
        public let nonce: Data
        public let tag: Data
        public let ephemeralPublicKey: Data
        public let keyId: String
    }

    // MARK: - Initialization

    public init() {}

    // MARK: - Public Methods

    /// Generate a new Key Encryption Key in Secure Enclave
    public func generateKeyEncryptionKey() throws -> SecureEnclave.P256.Signing.PrivateKey {
        guard SecureEnclave.isAvailable else {
            throw SecureEnclaveError.notAvailable
        }

        do {
            let privateKey = try SecureEnclave.P256.Signing.PrivateKey()
            try storeKeyReference(privateKey, tag: keyTag)
            return privateKey
        } catch {
            throw SecureEnclaveError.keyGenerationFailed(error.localizedDescription)
        }
    }

    /// Retrieve existing Key Encryption Key
    public func getKeyEncryptionKey() throws -> SecureEnclave.P256.Signing.PrivateKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag.data(using: .utf8)!,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess else {
            if status == errSecItemNotFound {
                throw SecureEnclaveError.keyNotFound
            }
            throw SecureEnclaveError.invalidKey
        }

        // Reconstruct the key from keychain
        return try reconstructKey(from: item!)
    }

    /// Delete Key Encryption Key
    public func deleteKeyEncryptionKey() throws {
        // Mock implementation for demo
    }

    /// Encrypt Bitcoin private key with Secure Enclave KEK
    public func encryptBitcoinKey(_ bitcoinKey: Data) throws -> EncryptedKey {
        // Generate ephemeral key for ECIES
        let ephemeralKey = P256.KeyAgreement.PrivateKey()
        let kek = try getOrCreateKEK()

        // Perform ECDH to derive shared secret
        let sharedSecret = try kek.sharedSecretFromKeyAgreement(
            with: ephemeralKey.publicKey
        )

        // Derive symmetric key from shared secret
        let symmetricKey = sharedSecret.x963DerivedSymmetricKey(
            using: SHA256.self,
            sharedSecretLength: 32,
            sharedInfoData: Data(),
            outputByteCount: 32
        )

        // Encrypt the Bitcoin key using ChaCha20-Poly1305
        let sealedBox = try ChaChaPoly.seal(
            bitcoinKey,
            using: symmetricKey
        )

        return EncryptedKey(
            encryptedData: sealedBox.ciphertext,
            nonce: sealedBox.nonce,
            tag: sealedBox.tag,
            ephemeralPublicKey: ephemeralKey.publicKey.rawRepresentation,
            keyId: keyTag
        )
    }

    /// Decrypt Bitcoin private key with Secure Enclave KEK
    public func decryptBitcoinKey(_ encryptedKey: EncryptedKey) throws -> Data {
        let kek = try getKeyEncryptionKey()

        // Reconstruct ephemeral public key
        let ephemeralPublicKey = try P256.KeyAgreement.PublicKey(
            rawRepresentation: encryptedKey.ephemeralPublicKey
        )

        // Perform ECDH to derive shared secret
        let sharedSecret = try kek.sharedSecretFromKeyAgreement(
            with: ephemeralPublicKey
        )

        // Derive same symmetric key
        let symmetricKey = sharedSecret.x963DerivedSymmetricKey(
            using: SHA256.self,
            sharedSecretLength: 32,
            sharedInfoData: Data(),
            outputByteCount: 32
        )

        // Decrypt the Bitcoin key
        let sealedBox = try ChaChaPoly.SealedBox(
            nonce: ChaChaPoly.Nonce(data: encryptedKey.nonce),
            ciphertext: encryptedKey.encryptedData,
            tag: encryptedKey.tag
        )

        return try ChaChaPoly.open(sealedBox, using: symmetricKey)
    }

    /// Check if Secure Enclave is available
    public static var isAvailable: Bool {
        return SecureEnclave.isAvailable
    }

    // MARK: - Private Methods

    private func getOrCreateKEK() throws -> SecureEnclave.P256.KeyAgreement.PrivateKey {
        do {
            return try SecureEnclave.P256.KeyAgreement.PrivateKey(
                dataRepresentation: getStoredKeyData()
            )
        } catch {
            // Key doesn't exist, create new one
            let newKey = try SecureEnclave.P256.KeyAgreement.PrivateKey()
            try storeKeyReference(newKey, tag: keyTag)
            return newKey
        }
    }

    private func storeKeyReference<T: SecureEnclaveKey>(_ key: T, tag: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: tag.data(using: .utf8)!,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecValueData as String: key.dataRepresentation,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecAttrSynchronizable as String: false
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess || status == errSecDuplicateItem else {
            throw SecureEnclaveError.keyGenerationFailed("Failed to store key: \(status)")
        }
    }

    private func getStoredKeyData() throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag.data(using: .utf8)!,
            kSecReturnData as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess,
              let keyData = item as? Data else {
            throw SecureEnclaveError.keyNotFound
        }

        return keyData
    }

    private func reconstructKey(from item: CFTypeRef) throws -> SecureEnclave.P256.Signing.PrivateKey {
        // This is a simplified version - actual implementation would need proper reconstruction
        throw SecureEnclaveError.notImplemented
    }

    // MARK: - Biometric Protection

    public func protectWithBiometrics(_ key: Data) throws -> Data {
        laContext.localizedReason = "Authenticate to access your Bitcoin wallet"
        laContext.localizedFallbackTitle = "Use Passcode"

        var error: NSError?
        guard laContext.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            throw SecureEnclaveError.biometricNotAvailable(error?.localizedDescription ?? "Unknown error")
        }

        // Create access control with biometric requirement
        guard let access = SecAccessControlCreateWithFlags(
            nil,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            .biometryCurrentSet,
            nil
        ) else {
            throw SecureEnclaveError.accessControlCreationFailed
        }

        // Store key with biometric protection
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: "\(keyTag).biometric".data(using: .utf8)!,
            kSecValueData as String: key,
            kSecAttrAccessControl as String: access
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw SecureEnclaveError.biometricProtectionFailed
        }

        return key
    }
}

// MARK: - Secure Enclave Errors

public enum SecureEnclaveError: LocalizedError {
    case keyGenerationFailed(String)
    case keyNotFound
    case invalidKey
    case keyDeletionFailed
    case encryptionFailed(String)
    case decryptionFailed(String)
    case notAvailable
    case biometricNotAvailable(String)
    case biometricProtectionFailed
    case accessControlCreationFailed
    case notImplemented

    public var errorDescription: String? {
        switch self {
        case .keyGenerationFailed(let message):
            return "Key generation failed: \(message)"
        case .keyNotFound:
            return "Key not found in Secure Enclave"
        case .invalidKey:
            return "Invalid key retrieved from Secure Enclave"
        case .keyDeletionFailed:
            return "Failed to delete key from Secure Enclave"
        case .encryptionFailed(let message):
            return "Encryption failed: \(message)"
        case .decryptionFailed(let message):
            return "Decryption failed: \(message)"
        case .notAvailable:
            return "Secure Enclave is not available on this device"
        case .biometricNotAvailable(let message):
            return "Biometric authentication not available: \(message)"
        case .biometricProtectionFailed:
            return "Failed to protect key with biometrics"
        case .accessControlCreationFailed:
            return "Failed to create access control for key"
        case .notImplemented:
            return "Feature not yet implemented"
        }
    }
}

// MARK: - Protocol for Secure Enclave Keys

protocol SecureEnclaveKey {
    var dataRepresentation: Data { get }
}