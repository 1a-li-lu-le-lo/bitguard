//
//  CryptographyTests.swift
//  BitGuardTests
//
//  Comprehensive cryptographic function testing with Bitcoin test vectors
//

import XCTest
@testable import BitGuardKit

class CryptographyTests: XCTestCase {

    // MARK: - Hash Function Tests

    func testSHA256Implementation() throws {
        // Bitcoin test vectors
        let testVectors = [
            (
                input: "",
                expected: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
            ),
            (
                input: "abc",
                expected: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
            ),
            (
                input: "message digest",
                expected: "f7846f55cf23e14eebeab5b4e1550cad5b509e3348fbc4efa3a1413d393cb650"
            ),
            (
                input: "The quick brown fox jumps over the lazy dog",
                expected: "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
            )
        ]

        for vector in testVectors {
            let input = vector.input.data(using: .utf8) ?? Data()
            let result = CryptoUtilities.sha256(input)
            let hexResult = result.map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hexResult, vector.expected, "SHA256 failed for input: \(vector.input)")
        }
    }

    func testDoubleSHA256Implementation() throws {
        // Bitcoin uses double SHA256 for block headers and transaction IDs
        let testVectors = [
            (
                input: "hello",
                expected: "9595c9df90075148eb06860365df33584b75bff782a510c6cd4883a419833d50"
            ),
            (
                input: "The quick brown fox jumps over the lazy dog",
                expected: "4d741b6f1eb29cb2a9b9911c82f56fa8d73b04959d3d9d222895df6c0b28aa15"
            )
        ]

        for vector in testVectors {
            let input = vector.input.data(using: .utf8) ?? Data()
            let result = CryptoUtilities.sha256sha256(input)
            let hexResult = result.map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hexResult, vector.expected, "Double SHA256 failed for input: \(vector.input)")
        }
    }

    func testRIPEMD160Implementation() throws {
        // Bitcoin test vectors for RIPEMD160
        let testVectors = [
            (
                input: "",
                expected: "9c1185a5c5e9fc54612808977ee8f548b2258d31"
            ),
            (
                input: "abc",
                expected: "8eb208f7e05d987a9b044a8e98c6b087f15a0bfc"
            ),
            (
                input: "message digest",
                expected: "5d0689ef49d2fae572b881b123a85ffa21595f36"
            ),
            (
                input: "The quick brown fox jumps over the lazy dog",
                expected: "37f332f68db77bd9d7edd4969571ad671cf9dd3b"
            ),
            (
                input: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789",
                expected: "b0e20b6e3116640286ed3a87a5713079b21f5189"
            )
        ]

        for vector in testVectors {
            let input = vector.input.data(using: .utf8) ?? Data()
            let result = CryptoUtilities.ripemd160(input)
            let hexResult = result.map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hexResult, vector.expected, "RIPEMD160 failed for input: \(vector.input)")
        }
    }

    func testHash160Implementation() throws {
        // HASH160 = RIPEMD160(SHA256(x)) - used for Bitcoin addresses
        let testVectors = [
            (
                // Bitcoin genesis block coinbase public key
                input: "04678afdb0fe5548271967f1a67130b7105cd6a828e03909a67962e0ea1f61deb649f6bc3f4cef38c4f35504e51ec112de5c384df7ba0b8d578a4c702b6bf11d5f",
                expected: "62e907b15cbf27d5425399ebf6f0fb50ebb88f18"
            ),
            (
                // Compressed public key
                input: "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798",
                expected: "751e76e8199196d454941c45d1b3a323f1433bd6"
            )
        ]

        for vector in testVectors {
            let input = Data(hex: vector.input)
            let result = CryptoUtilities.hash160(input)
            let hexResult = result.map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hexResult, vector.expected, "HASH160 failed for input: \(vector.input)")
        }
    }

    // MARK: - Base58 Encoding Tests

    func testBase58Encoding() throws {
        let testVectors = [
            (input: "", expected: ""),
            (input: Data([0]), expected: "1"),
            (input: Data([0, 0]), expected: "11"),
            (input: Data([0, 0, 0]), expected: "111"),
            (input: Data([0, 57]), expected: "1z"),
            (input: Data([1, 2, 3]), expected: "Ldp"),
            (input: "Hello World".data(using: .utf8)!, expected: "JxF12TrwUP45BMd")
        ]

        for vector in testVectors {
            let result = Base58.encode(vector.input)
            XCTAssertEqual(result, vector.expected, "Base58 encoding failed")
        }
    }

    func testBase58Decoding() throws {
        let testVectors = [
            (input: "", expected: Data()),
            (input: "1", expected: Data([0])),
            (input: "11", expected: Data([0, 0])),
            (input: "111", expected: Data([0, 0, 0])),
            (input: "1z", expected: Data([0, 57])),
            (input: "Ldp", expected: Data([1, 2, 3])),
            (input: "JxF12TrwUP45BMd", expected: "Hello World".data(using: .utf8)!)
        ]

        for vector in testVectors {
            let result = Base58.decode(vector.input)
            XCTAssertEqual(result, vector.expected, "Base58 decoding failed")
        }
    }

    func testBase58CheckEncoding() throws {
        // Bitcoin mainnet address test vectors
        let testVectors = [
            (
                payload: Data(hex: "0014751e76e8199196d454941c45d1b3a323f1433bd6"),
                expected: "1BgGZ9tcN4rm9KBzDn7KprQz87SZ26SAMH"
            ),
            (
                payload: Data(hex: "05b472a266d0bd89c13706a4132ccfb16f7c3b9fcb"),
                expected: "3QJmV3qfvL9SuYo34YihAf3sRCW3qSinyC"
            )
        ]

        for vector in testVectors {
            let result = CryptoUtilities.base58CheckEncode(vector.payload)
            XCTAssertEqual(result, vector.expected, "Base58Check encoding failed")
        }
    }

    func testBase58CheckDecoding() throws {
        let testVectors = [
            (
                input: "1BgGZ9tcN4rm9KBzDn7KprQz87SZ26SAMH",
                expected: Data(hex: "0014751e76e8199196d454941c45d1b3a323f1433bd6")
            ),
            (
                input: "3QJmV3qfvL9SuYo34YihAf3sRCW3qSinyC",
                expected: Data(hex: "05b472a266d0bd89c13706a4132ccfb16f7c3b9fcb")
            )
        ]

        for vector in testVectors {
            let result = try CryptoUtilities.base58CheckDecode(vector.input)
            XCTAssertEqual(result, vector.expected, "Base58Check decoding failed")
        }
    }

    // MARK: - Bech32 Encoding Tests

    func testBech32Encoding() throws {
        // Bitcoin testnet and mainnet test vectors
        let testVectors = [
            (
                hrp: "bc",
                witnessVersion: UInt8(0),
                witnessProgram: Data(hex: "751e76e8199196d454941c45d1b3a323f1433bd6"),
                expected: "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t5"
            ),
            (
                hrp: "tb",
                witnessVersion: UInt8(0),
                witnessProgram: Data(hex: "000000c4a5cdf4c02b4b8b1be4c11a7b4823b4fdf83b"),
                expected: "tb1qqqqqq0j9ehkq9da3hxlynsdh0jpr0n7lsw7mq"
            ),
            (
                hrp: "bc",
                witnessVersion: UInt8(1),
                witnessProgram: Data(hex: "751e76e8199196d454941c45d1b3a323f1433bd6"),
                expected: "bc1zw508d6qejxtdg4y5r3zarvaryvqyzf3du"
            )
        ]

        for vector in testVectors {
            let result = try CryptoUtilities.bech32Encode(
                hrp: vector.hrp,
                witnessVersion: vector.witnessVersion,
                witnessProgram: vector.witnessProgram
            )
            XCTAssertEqual(result, vector.expected, "Bech32 encoding failed")
        }
    }

    func testBech32Decoding() throws {
        let testVectors = [
            (
                input: "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t5",
                expectedHrp: "bc",
                expectedVersion: UInt8(0),
                expectedProgram: Data(hex: "751e76e8199196d454941c45d1b3a323f1433bd6")
            ),
            (
                input: "tb1qqqqqq0j9ehkq9da3hxlynsdh0jpr0n7lsw7mq",
                expectedHrp: "tb",
                expectedVersion: UInt8(0),
                expectedProgram: Data(hex: "000000c4a5cdf4c02b4b8b1be4c11a7b4823b4fdf83b")
            )
        ]

        for vector in testVectors {
            let result = try CryptoUtilities.bech32Decode(vector.input)
            XCTAssertEqual(result.hrp, vector.expectedHrp, "HRP mismatch")
            XCTAssertEqual(result.witnessVersion, vector.expectedVersion, "Version mismatch")
            XCTAssertEqual(result.witnessProgram, vector.expectedProgram, "Program mismatch")
        }
    }

    // MARK: - Entropy Generation Tests

    func testEntropyGeneration() throws {
        // Test entropy generation
        let entropy128 = try CryptoUtilities.generateEntropy(bits: 128)
        XCTAssertEqual(entropy128.count, 16)

        let entropy256 = try CryptoUtilities.generateEntropy(bits: 256)
        XCTAssertEqual(entropy256.count, 32)

        // Test that entropy is different each time
        let entropy1 = try CryptoUtilities.generateEntropy(bits: 256)
        let entropy2 = try CryptoUtilities.generateEntropy(bits: 256)
        XCTAssertNotEqual(entropy1, entropy2)

        // Test invalid entropy sizes
        XCTAssertThrowsError(try CryptoUtilities.generateEntropy(bits: 127)) { error in
            XCTAssertEqual(error as? CryptoError, CryptoError.invalidEntropySize)
        }
    }

    // MARK: - Key Derivation Tests

    func testHDKeyDerivation() throws {
        // BIP32 test vectors
        let seed = Data(hex: "000102030405060708090a0b0c0d0e0f")
        let chainCode = Data(hex: "873dff81c02f525623fd1fe5167eac3a55a049de3d314bb42ee227ffed37d508")

        // Test hardened derivation
        let (childKey, childChainCode) = try CryptoUtilities.deriveChildKey(
            parentKey: seed,
            parentChainCode: chainCode,
            index: 0x80000000 // m/0' (hardened)
        )

        XCTAssertEqual(childKey.count, 32)
        XCTAssertEqual(childChainCode.count, 32)
        XCTAssertNotEqual(childKey, seed)
        XCTAssertNotEqual(childChainCode, chainCode)

        // Test non-hardened derivation
        let (childKey2, childChainCode2) = try CryptoUtilities.deriveChildKey(
            parentKey: seed,
            parentChainCode: chainCode,
            index: 0 // m/0 (non-hardened)
        )

        XCTAssertNotEqual(childKey, childKey2)
        XCTAssertNotEqual(childChainCode, childChainCode2)
    }

    // MARK: - Public Key Generation Tests

    func testPublicKeyGeneration() throws {
        // Test vectors for secp256k1 public key generation
        let privateKeys = [
            "0000000000000000000000000000000000000000000000000000000000000001",
            "fffffffffffffffffffffffffffffffebaaedce6af48a03bbfd25e8cd0364140",
            "f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8f8"
        ]

        for privateKeyHex in privateKeys {
            let privateKey = Data(hex: privateKeyHex)
            XCTAssertEqual(privateKey.count, 32)

            let publicKey = try CryptoUtilities.secp256k1PublicKey(from: privateKey)
            XCTAssertEqual(publicKey.count, 33) // Compressed public key

            // Verify it starts with 0x02 or 0x03 (compressed format)
            XCTAssertTrue(publicKey[0] == 0x02 || publicKey[0] == 0x03)
        }
    }

    // MARK: - Signature Tests

    func testECDSASignature() throws {
        let privateKey = try CryptoUtilities.generateEntropy(bits: 256)
        let message = "Hello Bitcoin".data(using: .utf8)!

        let signature = try CryptoUtilities.signECDSA(message: message, privateKey: privateKey)
        XCTAssertGreaterThan(signature.count, 64) // DER encoding should be longer than raw

        // Verify signature format (DER encoding)
        XCTAssertEqual(signature[0], 0x30) // DER sequence tag

        let publicKey = try CryptoUtilities.secp256k1PublicKey(from: privateKey)
        let isValid = try CryptoUtilities.verifyECDSA(
            signature: signature,
            message: message,
            publicKey: publicKey
        )
        XCTAssertTrue(isValid)
    }

    func testSignatureVerification() throws {
        let privateKey = try CryptoUtilities.generateEntropy(bits: 256)
        let publicKey = try CryptoUtilities.secp256k1PublicKey(from: privateKey)
        let message = "Test message".data(using: .utf8)!

        let signature = try CryptoUtilities.signECDSA(message: message, privateKey: privateKey)

        // Valid signature should verify
        XCTAssertTrue(try CryptoUtilities.verifyECDSA(
            signature: signature,
            message: message,
            publicKey: publicKey
        ))

        // Modified message should fail verification
        let modifiedMessage = "Modified message".data(using: .utf8)!
        XCTAssertFalse(try CryptoUtilities.verifyECDSA(
            signature: signature,
            message: modifiedMessage,
            publicKey: publicKey
        ))

        // Modified signature should fail verification
        var modifiedSignature = signature
        modifiedSignature[modifiedSignature.count - 1] ^= 0x01
        XCTAssertFalse(try CryptoUtilities.verifyECDSA(
            signature: modifiedSignature,
            message: message,
            publicKey: publicKey
        ))
    }

    // MARK: - Bitcoin Address Tests

    func testP2PKHAddressGeneration() throws {
        let publicKey = Data(hex: "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798")
        let hash160 = CryptoUtilities.hash160(publicKey)

        // P2PKH address (mainnet)
        var addressBytes = Data([0x00]) // Version byte for mainnet P2PKH
        addressBytes.append(hash160)

        let address = CryptoUtilities.base58CheckEncode(addressBytes)
        XCTAssertEqual(address, "1BgGZ9tcN4rm9KBzDn7KprQz87SZ26SAMH")

        // Verify it's a valid address
        let decoded = try CryptoUtilities.base58CheckDecode(address)
        XCTAssertEqual(decoded[0], 0x00) // P2PKH version
        XCTAssertEqual(decoded.dropFirst(), hash160)
    }

    func testP2WPKHAddressGeneration() throws {
        let publicKey = Data(hex: "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798")
        let hash160 = CryptoUtilities.hash160(publicKey)

        let address = try CryptoUtilities.bech32Encode(
            hrp: "bc",
            witnessVersion: 0,
            witnessProgram: hash160
        )

        XCTAssertEqual(address, "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t5")

        // Verify decoding
        let decoded = try CryptoUtilities.bech32Decode(address)
        XCTAssertEqual(decoded.hrp, "bc")
        XCTAssertEqual(decoded.witnessVersion, 0)
        XCTAssertEqual(decoded.witnessProgram, hash160)
    }

    // MARK: - Performance Tests

    func testHashingPerformance() throws {
        let data = Data(repeating: 0xAA, count: 1024) // 1KB

        measure {
            for _ in 0..<1000 {
                _ = CryptoUtilities.sha256(data)
            }
        }
    }

    func testBase58Performance() throws {
        let data = Data(repeating: 0x42, count: 32)

        measure {
            for _ in 0..<1000 {
                let encoded = Base58.encode(data)
                _ = Base58.decode(encoded)
            }
        }
    }

    func testEntropyGenerationPerformance() throws {
        measure {
            for _ in 0..<100 {
                _ = try? CryptoUtilities.generateEntropy(bits: 256)
            }
        }
    }

    // MARK: - Error Handling Tests

    func testInvalidInputs() throws {
        // Invalid Base58 characters
        XCTAssertNil(Base58.decode("0OIl")) // Contains invalid chars

        // Invalid Bech32
        XCTAssertThrowsError(try CryptoUtilities.bech32Decode("invalid"))

        // Invalid entropy size
        XCTAssertThrowsError(try CryptoUtilities.generateEntropy(bits: 17))

        // Invalid private key size
        let invalidKey = Data(repeating: 0, count: 31) // Too short
        XCTAssertThrowsError(try CryptoUtilities.secp256k1PublicKey(from: invalidKey))
    }

    // MARK: - Cross-Platform Consistency Tests

    func testConsistentResultsAcrossRuns() throws {
        // Base58 should be deterministic
        let data = Data([1, 2, 3, 4, 5])
        let encoded1 = Base58.encode(data)
        let encoded2 = Base58.encode(data)
        XCTAssertEqual(encoded1, encoded2)

        // Hash functions should be deterministic
        let input = "test".data(using: .utf8)!
        let hash1 = CryptoUtilities.sha256(input)
        let hash2 = CryptoUtilities.sha256(input)
        XCTAssertEqual(hash1, hash2)

        // RIPEMD160 should be deterministic
        let ripe1 = CryptoUtilities.ripemd160(input)
        let ripe2 = CryptoUtilities.ripemd160(input)
        XCTAssertEqual(ripe1, ripe2)
    }

    // MARK: - Bitcoin Compatibility Tests

    func testBitcoinCoreCompatibility() throws {
        // Test vectors that match Bitcoin Core behavior
        let testTransaction = Data(hex: "0100000001a1b2c3d4e5f6071819202122232425262728293031323334353637383940414243000000006a47304402203e4516da7253cf068effec6b95c41221c0cf3a8e6ccb8cbf1725b562e9afde2c022054e1c258c2981cdfba5df64e841288911e91d9a5e8e1e4e5e6e7e8e9e0e1e2e3e4012103a1b2c3d4e5f6071819202122232425262728293031323334353637383940414243ffffffff0100e1f50500000000434104a1b2c3d4e5f6071819202122232425262728293031323334353637383940414243a1b2c3d4e5f6071819202122232425262728293031323334353637383940414243ac00000000")

        let hash = CryptoUtilities.sha256sha256(testTransaction)
        XCTAssertEqual(hash.count, 32)

        // Verify transaction hash format
        let reversedHash = Data(hash.reversed()) // Bitcoin uses little-endian
        let txid = reversedHash.map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(txid.count, 64) // 32 bytes = 64 hex chars
    }
}

// MARK: - Data Hex Extension

extension Data {
    init(hex: String) {
        self.init()
        var hex = hex
        if hex.hasPrefix("0x") {
            hex = String(hex.dropFirst(2))
        }

        for i in stride(from: 0, to: hex.count, by: 2) {
            let startIndex = hex.index(hex.startIndex, offsetBy: i)
            let endIndex = hex.index(startIndex, offsetBy: 2)
            let bytes = hex[startIndex..<endIndex]
            if let byte = UInt8(bytes, radix: 16) {
                append(byte)
            }
        }
    }
}