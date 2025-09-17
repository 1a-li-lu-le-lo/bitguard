//
//  SecureEnclaveManager.swift
//  BitGuard
//
//  Manages Secure Enclave operations for key generation, storage, and cryptographic operations.
//

import Foundation
import CryptoKit
import LocalAuthentication
import Security

enum SecureEnclaveError: LocalizedError {
    case unavailable
    case keyGenerationFailed
    case keyNotFound
    case encryptionFailed
    case decryptionFailed
    case authenticationFailed
    case invalidData

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Secure Enclave is not available on this device"
        case .keyGenerationFailed:
            return "Failed to generate key in Secure Enclave"
        case .keyNotFound:
            return "Key not found in Secure Enclave"
        case .encryptionFailed:
            return "Failed to encrypt data"
        case .decryptionFailed:
            return "Failed to decrypt data"
        case .authenticationFailed:
            return "Authentication failed"
        case .invalidData:
            return "Invalid data format"
        }
    }
}

class SecureEnclaveManager {

    static let shared = SecureEnclaveManager()

    private let keyTag = "io.bitguard.secure-enclave.kek"
    private let context = LAContext()

    private init() {}

    // MARK: - Public Methods

    /// Check if Secure Enclave is available on this device
    var isAvailable: Bool {
        return SecureEnclave.isAvailable
    }

    /// Generate a new P-256 key pair in the Secure Enclave
    func generateKeyEncryptionKey() throws -> SecKey {
        guard isAvailable else {
            throw SecureEnclaveError.unavailable
        }

        // Configure key generation parameters
        let access = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .biometryCurrentSet],
            nil
        )!

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: keyTag.data(using: .utf8)!,
                kSecAttrAccessControl as String: access
            ]
        ]

        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            throw error?.takeRetainedValue() ?? SecureEnclaveError.keyGenerationFailed
        }

        return privateKey
    }

    /// Retrieve existing key from Secure Enclave
    func getKeyEncryptionKey() throws -> SecKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag.data(using: .utf8)!,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess,
              let key = item else {
            throw SecureEnclaveError.keyNotFound
        }

        return key as! SecKey
    }

    /// Encrypt Bitcoin private key using Secure Enclave P-256 key
    func encryptBitcoinKey(_ bitcoinKey: Data) throws -> EncryptedKey {
        let kek = try getOrCreateKeyEncryptionKey()

        guard let publicKey = SecKeyCopyPublicKey(kek) else {
            throw SecureEnclaveError.encryptionFailed
        }

        // Use ECIES encryption
        let algorithm = SecKeyAlgorithm.eciesEncryptionCofactorX963SHA256AESGCM

        guard SecKeyIsAlgorithmSupported(publicKey, .encrypt, algorithm) else {
            throw SecureEnclaveError.encryptionFailed
        }

        var error: Unmanaged<CFError>?
        guard let encryptedData = SecKeyCreateEncryptedData(
            publicKey,
            algorithm,
            bitcoinKey as CFData,
            &error
        ) else {
            throw error?.takeRetainedValue() ?? SecureEnclaveError.encryptionFailed
        }

        return EncryptedKey(
            encryptedData: encryptedData as Data,
            keyTag: keyTag,
            algorithm: algorithm.rawValue as String,
            createdAt: Date()
        )
    }

    /// Decrypt Bitcoin private key with biometric authentication
    func decryptBitcoinKey(_ encryptedKey: EncryptedKey) async throws -> Data {
        // Verify biometric authentication
        try await authenticateWithBiometrics()

        let kek = try getKeyEncryptionKey()
        let algorithm = SecKeyAlgorithm.eciesEncryptionCofactorX963SHA256AESGCM

        guard SecKeyIsAlgorithmSupported(kek, .decrypt, algorithm) else {
            throw SecureEnclaveError.decryptionFailed
        }

        var error: Unmanaged<CFError>?
        guard let decryptedData = SecKeyCreateDecryptedData(
            kek,
            algorithm,
            encryptedKey.encryptedData as CFData,
            &error
        ) else {
            throw error?.takeRetainedValue() ?? SecureEnclaveError.decryptionFailed
        }

        return decryptedData as Data
    }

    /// Delete key from Secure Enclave
    func deleteKeyEncryptionKey() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag.data(using: .utf8)!,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom
        ]

        let status = SecItemDelete(query as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            throw SecureEnclaveError.keyNotFound
        }
    }

    // MARK: - Private Methods

    private func getOrCreateKeyEncryptionKey() throws -> SecKey {
        do {
            return try getKeyEncryptionKey()
        } catch {
            return try generateKeyEncryptionKey()
        }
    }

    private func authenticateWithBiometrics() async throws {
        context.localizedReason = "Authenticate to access your Bitcoin wallet"
        context.localizedFallbackTitle = "Use Passcode"

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Unlock your Bitcoin wallet"
            )

            if !success {
                throw SecureEnclaveError.authenticationFailed
            }
        } catch {
            throw SecureEnclaveError.authenticationFailed
        }
    }
}

// MARK: - Supporting Types

struct EncryptedKey: Codable {
    let encryptedData: Data
    let keyTag: String
    let algorithm: String
    let createdAt: Date

    var isValid: Bool {
        return !encryptedData.isEmpty && !keyTag.isEmpty
    }
}

// MARK: - Secure Memory Handling

extension SecureEnclaveManager {

    /// Securely handle sensitive data in memory
    func securelyProcessData<T>(_ data: Data, operation: (Data) throws -> T) rethrows -> T {
        defer {
            // Overwrite memory after use
            data.withUnsafeMutableBytes { bytes in
                memset(bytes.baseAddress, 0, bytes.count)
            }
        }

        return try autoreleasepool {
            try operation(data)
        }
    }

    /// Secure string handling
    func securelyProcessString<T>(_ string: String, operation: (String) throws -> T) rethrows -> T {
        var mutableString = string
        defer {
            // Overwrite string memory
            mutableString.withUTF8 { buffer in
                memset(UnsafeMutableRawPointer(mutating: buffer.baseAddress), 0, buffer.count)
            }
        }

        return try operation(mutableString)
    }
}

// MARK: - Jailbreak Detection

extension SecureEnclaveManager {

    /// Check if device is jailbroken
    var isJailbroken: Bool {
        #if targetEnvironment(simulator)
        return false
        #else

        // Check for suspicious files
        let suspiciousPaths = [
            "/Applications/Cydia.app",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt/",
            "/private/var/lib/cydia",
            "/private/var/stash"
        ]

        for path in suspiciousPaths {
            if FileManager.default.fileExists(atPath: path) {
                return true
            }
        }

        // Check if we can write outside sandbox
        let testPath = "/private/test_\(UUID().uuidString).txt"
        do {
            try "test".write(toFile: testPath, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(atPath: testPath)
            return true
        } catch {
            // Expected behavior - cannot write outside sandbox
        }

        // Check for suspicious URL schemes
        if UIApplication.shared.canOpenURL(URL(string: "cydia://")!) {
            return true
        }

        // Check dyld for injected libraries
        let libraryCount = _dyld_image_count()
        for i in 0..<libraryCount {
            if let name = _dyld_get_image_name(i) {
                let libName = String(cString: name)
                if libName.contains("MobileSubstrate") ||
                   libName.contains("SSLKillSwitch") ||
                   libName.contains("cycript") {
                    return true
                }
            }
        }

        return false
        #endif
    }

    /// Ensure security environment is safe
    func validateSecurityEnvironment() throws {
        guard !isJailbroken else {
            throw SecureEnclaveError.unavailable
        }

        guard isAvailable else {
            throw SecureEnclaveError.unavailable
        }
    }
}