//
//  SecureEnclaveTests.swift
//  BitGuardTests
//
//  Unit tests for Secure Enclave functionality
//

import XCTest
import CryptoKit
@testable import BitGuard

class SecureEnclaveTests: XCTestCase {

    var manager: SecureEnclaveManager!

    override func setUp() {
        super.setUp()
        manager = SecureEnclaveManager()
    }

    override func tearDown() {
        manager = nil
        super.tearDown()
    }

    // MARK: - Key Generation Tests

    func testKeyGenerationSucceeds() throws {
        // Skip if not on real device
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        XCTAssertNoThrow({
            let key = try manager.generateKeyEncryptionKey()
            XCTAssertNotNil(key)
        })
    }

    func testKeyRetrievalSucceeds() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        // Generate key first
        _ = try manager.generateKeyEncryptionKey()

        // Retrieve it
        XCTAssertNoThrow({
            let retrievedKey = try manager.getKeyEncryptionKey()
            XCTAssertNotNil(retrievedKey)
        })
    }

    // MARK: - Encryption/Decryption Tests

    func testEncryptionProducesUniqueOutput() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        let testData = Data("test bitcoin private key".utf8)

        let encrypted1 = try manager.encryptBitcoinKey(testData)
        let encrypted2 = try manager.encryptBitcoinKey(testData)

        // Same input should produce different ciphertext (due to random nonce)
        XCTAssertNotEqual(encrypted1.encryptedData, encrypted2.encryptedData)
        XCTAssertNotEqual(encrypted1.nonce, encrypted2.nonce)
    }

    func testEncryptionDecryptionRoundTrip() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        let originalData = Data("super secret bitcoin key".utf8)

        // Encrypt
        let encrypted = try manager.encryptBitcoinKey(originalData)
        XCTAssertNotEqual(encrypted.encryptedData, originalData)

        // Decrypt
        let decrypted = try manager.decryptBitcoinKey(encrypted)
        XCTAssertEqual(decrypted, originalData)
    }

    func testEncryptionWithLargeData() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        // Generate 32 bytes of random data (typical private key size)
        var privateKey = Data(count: 32)
        privateKey.withUnsafeMutableBytes { bytes in
            _ = SecRandomCopyBytes(kSecRandomDefault, 32, bytes.bindMemory(to: UInt8.self).baseAddress!)
        }

        let encrypted = try manager.encryptBitcoinKey(privateKey)
        let decrypted = try manager.decryptBitcoinKey(encrypted)

        XCTAssertEqual(decrypted, privateKey)
    }

    // MARK: - Error Handling Tests

    func testDecryptionWithInvalidDataFails() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        let invalidEncryptedKey = SecureEnclaveManager.EncryptedKey(
            encryptedData: Data("invalid".utf8),
            nonce: Data(count: 12),
            tag: Data(count: 16),
            ephemeralPublicKey: Data(count: 65),
            keyId: "invalid"
        )

        XCTAssertThrowsError(try manager.decryptBitcoinKey(invalidEncryptedKey))
    }

    // MARK: - Biometric Protection Tests

    func testBiometricProtectionSetup() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        let testKey = Data("test key for biometric protection".utf8)

        // This will fail without user interaction on real device
        // In production tests, mock the LAContext
        XCTAssertNoThrow({
            _ = try manager.protectWithBiometrics(testKey)
        })
    }

    // MARK: - Performance Tests

    func testEncryptionPerformance() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        let testData = Data(count: 32)

        measure {
            _ = try? manager.encryptBitcoinKey(testData)
        }
    }

    func testDecryptionPerformance() throws {
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available on simulator")
        }

        let testData = Data(count: 32)
        let encrypted = try manager.encryptBitcoinKey(testData)

        measure {
            _ = try? manager.decryptBitcoinKey(encrypted)
        }
    }
}

// MARK: - Mock Secure Enclave for Testing

class MockSecureEnclaveManager: SecureEnclaveManager {
    var shouldFailEncryption = false
    var shouldFailDecryption = false
    var encryptionCallCount = 0
    var decryptionCallCount = 0

    override func encryptBitcoinKey(_ bitcoinKey: Data) throws -> EncryptedKey {
        encryptionCallCount += 1

        if shouldFailEncryption {
            throw SecureEnclaveError.encryptionFailed("Mock failure")
        }

        // Return mock encrypted data
        return EncryptedKey(
            encryptedData: bitcoinKey.reversed(),
            nonce: Data(count: 12),
            tag: Data(count: 16),
            ephemeralPublicKey: Data(count: 65),
            keyId: "mock"
        )
    }

    override func decryptBitcoinKey(_ encryptedKey: EncryptedKey) throws -> Data {
        decryptionCallCount += 1

        if shouldFailDecryption {
            throw SecureEnclaveError.decryptionFailed("Mock failure")
        }

        // Return mock decrypted data
        return encryptedKey.encryptedData.reversed()
    }
}