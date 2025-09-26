//
//  BitcoinAddressTests.swift
//  BitGuardTests
//
//  Unit tests for Bitcoin address generation
//

import XCTest
@testable import BitGuard

class BitcoinAddressTests: XCTestCase {

    var addressManager: ProperAddressManager!

    override func setUp() {
        super.setUp()
        addressManager = ProperAddressManager(network: .mainnet)
    }

    // MARK: - Address Format Tests

    func testP2PKHAddressFormat() throws {
        let testPubKeyHash = Data(repeating: 0x00, count: 20)
        let address = try addressManager.generateP2PKHAddress(pubKeyHash: testPubKeyHash)

        XCTAssertTrue(address.starts(with: "1"))
        XCTAssertTrue(address.count >= 26 && address.count <= 35)
        XCTAssertTrue(isValidBase58(address))
    }

    func testP2WPKHAddressFormat() throws {
        let testPubKeyHash = Data(repeating: 0x00, count: 20)
        let address = try addressManager.generateP2WPKHAddress(pubKeyHash: testPubKeyHash)

        XCTAssertTrue(address.starts(with: "bc1"))
        XCTAssertEqual(address.count, 42) // P2WPKH is always 42 chars
        XCTAssertTrue(isValidBech32(address))
    }

    func testP2SHAddressFormat() throws {
        let testScript = Data(repeating: 0x00, count: 25)
        let address = try addressManager.generateP2SHAddress(script: testScript)

        XCTAssertTrue(address.starts(with: "3"))
        XCTAssertTrue(address.count >= 26 && address.count <= 35)
        XCTAssertTrue(isValidBase58(address))
    }

    func testP2WSHAddressFormat() throws {
        let testScript = Data(repeating: 0x00, count: 34)
        let address = try addressManager.generateP2WSHAddress(script: testScript)

        XCTAssertTrue(address.starts(with: "bc1"))
        XCTAssertEqual(address.count, 62) // P2WSH is always 62 chars
        XCTAssertTrue(isValidBech32(address))
    }

    // MARK: - Testnet Address Tests

    func testTestnetAddresses() throws {
        let testnetManager = ProperAddressManager(network: .testnet)
        let testPubKeyHash = Data(repeating: 0x00, count: 20)

        // P2PKH testnet
        let p2pkh = try testnetManager.generateP2PKHAddress(pubKeyHash: testPubKeyHash)
        XCTAssertTrue(p2pkh.starts(with: "m") || p2pkh.starts(with: "n"))

        // P2WPKH testnet
        let p2wpkh = try testnetManager.generateP2WPKHAddress(pubKeyHash: testPubKeyHash)
        XCTAssertTrue(p2wpkh.starts(with: "tb1"))

        // P2SH testnet
        let testScript = Data(repeating: 0x00, count: 25)
        let p2sh = try testnetManager.generateP2SHAddress(script: testScript)
        XCTAssertTrue(p2sh.starts(with: "2"))
    }

    // MARK: - Multisig Address Tests

    func testMultisigScriptGeneration() throws {
        let pubKeys = [
            Data(repeating: 0x02, count: 33),
            Data(repeating: 0x03, count: 33),
            Data(repeating: 0x04, count: 33)
        ]

        let script = try addressManager.buildMultisigScript(m: 2, publicKeys: pubKeys)

        // Check script structure
        XCTAssertEqual(script[0], 0x52) // OP_2
        XCTAssertEqual(script[script.count - 2], 0x53) // OP_3
        XCTAssertEqual(script[script.count - 1], 0xae) // OP_CHECKMULTISIG
    }

    func testMultisigAddressGeneration() throws {
        let config = MultisigConfiguration(
            requiredSignatures: 2,
            totalCosigners: 3,
            cosigners: createTestCosigners(),
            scriptType: .p2wsh
        )

        let address = try addressManager.generateMultisigAddress(
            config: config,
            index: 0,
            isChange: false
        )

        XCTAssertTrue(address.starts(with: "bc1"))
        XCTAssertEqual(address.count, 62) // P2WSH length
    }

    // MARK: - Derivation Path Tests

    func testDerivationPathGeneration() throws {
        let walletId = UUID()
        let masterKey = createTestExtendedPublicKey()

        // Test receive address
        let receiveAddress = try addressManager.generateNextAddress(
            for: walletId,
            masterPublicKey: masterKey,
            type: .p2wpkh,
            isChange: false
        )

        XCTAssertTrue(receiveAddress.derivationPath.contains("/0/"))
        XCTAssertTrue(receiveAddress.derivationPath.starts(with: "m/84'/0'/0'/0/"))

        // Test change address
        let changeAddress = try addressManager.generateNextAddress(
            for: walletId,
            masterPublicKey: masterKey,
            type: .p2wpkh,
            isChange: true
        )

        XCTAssertTrue(changeAddress.derivationPath.contains("/1/"))
        XCTAssertTrue(changeAddress.derivationPath.starts(with: "m/84'/0'/0'/1/"))
    }

    // MARK: - Error Handling Tests

    func testInvalidMultisigConfiguration() {
        // M > N should fail
        XCTAssertThrowsError(try addressManager.buildMultisigScript(
            m: 3,
            publicKeys: [Data(count: 33), Data(count: 33)]
        ))

        // Too many keys should fail
        let tooManyKeys = (0..<20).map { _ in Data(count: 33) }
        XCTAssertThrowsError(try addressManager.buildMultisigScript(
            m: 2,
            publicKeys: tooManyKeys
        ))

        // Zero M should fail
        XCTAssertThrowsError(try addressManager.buildMultisigScript(
            m: 0,
            publicKeys: [Data(count: 33), Data(count: 33)]
        ))
    }

    // MARK: - Performance Tests

    func testAddressGenerationPerformance() throws {
        let masterKey = createTestExtendedPublicKey()

        measure {
            for i in 0..<100 {
                _ = try? addressManager.generateNextAddress(
                    for: UUID(),
                    masterPublicKey: masterKey,
                    type: .p2wpkh,
                    isChange: i % 2 == 0
                )
            }
        }
    }

    // MARK: - Helper Methods

    private func isValidBase58(_ address: String) -> Bool {
        let base58Chars = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
        return address.allSatisfy { base58Chars.contains($0) }
    }

    private func isValidBech32(_ address: String) -> Bool {
        let bech32Chars = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
        let parts = address.split(separator: "1")
        guard parts.count == 2 else { return false }
        return parts[1].allSatisfy { bech32Chars.contains($0.lowercased()) }
    }

    private func createTestExtendedPublicKey() -> ExtendedPublicKey {
        return ExtendedPublicKey(
            publicKey: Data(repeating: 0x02, count: 33),
            chainCode: Data(repeating: 0x00, count: 32),
            depth: 0,
            parentFingerprint: Data(count: 4),
            childNumber: 0
        )
    }

    private func createTestCosigners() -> [WalletCosigner] {
        return [
            WalletCosigner(
                name: "Key 1",
                publicKey: PublicKey(
                    hex: Data(repeating: 0x02, count: 33).hexString,
                    xpub: "xpub...",
                    derivationPath: "m/84'/0'/0'"
                ),
                keySource: .secureEnclave,
                fingerprint: "abcd1234"
            ),
            WalletCosigner(
                name: "Key 2",
                publicKey: PublicKey(
                    hex: Data(repeating: 0x03, count: 33).hexString,
                    xpub: "xpub...",
                    derivationPath: "m/84'/0'/0'"
                ),
                keySource: .passkey,
                fingerprint: "efgh5678"
            ),
            WalletCosigner(
                name: "Key 3",
                publicKey: PublicKey(
                    hex: Data(repeating: 0x04, count: 33).hexString,
                    xpub: "xpub...",
                    derivationPath: "m/84'/0'/0'"
                ),
                keySource: .ledger,
                fingerprint: "ijkl9012"
            )
        ]
    }
}

// MARK: - Test Vectors

extension BitcoinAddressTests {

    func testKnownAddressVectors() throws {
        // Test vectors from BIP32/BIP44/BIP84 specifications
        struct TestVector {
            let pubKeyHash: Data
            let expectedP2PKH: String
            let expectedP2WPKH: String
        }

        let vectors = [
            TestVector(
                pubKeyHash: Data(hex: "89abcdefabbaabbaabbaabbaabbaabbaabbaabba")!,
                expectedP2PKH: "1DYjhwBGsRwWNpDjRfRA3cGvFjFiAPRR7s",
                expectedP2WPKH: "bc1q3x4um74thg4a52a6hw4fqddvyfhpv0jjvgzqe"
            )
            // Add more test vectors from BIP specifications
        ]

        for vector in vectors {
            let p2pkh = try addressManager.generateP2PKHAddress(pubKeyHash: vector.pubKeyHash)
            let p2wpkh = try addressManager.generateP2WPKHAddress(pubKeyHash: vector.pubKeyHash)

            XCTAssertEqual(p2pkh, vector.expectedP2PKH)
            XCTAssertEqual(p2wpkh, vector.expectedP2WPKH)
        }
    }
}