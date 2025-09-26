//
//  HardwareWalletMockTests.swift
//  BitGuardTests
//
//  Mock hardware wallet testing for security validation
//

import XCTest
@testable import BitGuardKit

class HardwareWalletMockTests: XCTestCase {

    // MARK: - Mock Hardware Wallet Implementation

    func testMockLedgerWallet() async throws {
        let device = HardwareDevice(
            type: .ledger,
            name: "Mock Ledger",
            connectionType: .bluetooth,
            identifier: "mock-ledger-123"
        )

        let mockWallet = MockLedgerWallet(device: device)

        // Test connection
        try await mockWallet.connect()
        XCTAssertTrue(mockWallet.isConnected)

        // Test public key derivation
        let publicKey = try await mockWallet.getPublicKey(path: "m/44'/0'/0'/0/0")
        XCTAssertEqual(publicKey.hex.count, 66) // 33 bytes compressed
        XCTAssertNotNil(publicKey.xpub)

        // Test device info
        let deviceInfo = try await mockWallet.getDeviceInfo()
        XCTAssertEqual(deviceInfo.model, "Mock Ledger Nano")
        XCTAssertTrue(deviceInfo.isInitialized)
        XCTAssertFalse(deviceInfo.isLocked)

        // Test firmware check
        let firmwareStatus = try await mockWallet.checkFirmwareVersion()
        XCTAssertEqual(firmwareStatus, .upToDate)
    }

    func testMockColdcardWallet() async throws {
        let device = HardwareDevice(
            type: .coldcard,
            name: "Mock Coldcard",
            connectionType: .qrCode,
            identifier: "mock-coldcard-456"
        )

        let mockWallet = MockColdcardWallet(device: device)

        // Test connection (always connected for QR-based)
        try await mockWallet.connect()
        XCTAssertTrue(mockWallet.isConnected)

        // Test device info
        let deviceInfo = try await mockWallet.getDeviceInfo()
        XCTAssertEqual(deviceInfo.model, "Mock Coldcard")
        XCTAssertTrue(deviceInfo.features.contains(.bitcoin))
        XCTAssertTrue(deviceInfo.features.contains(.multisig))
    }

    // MARK: - PSBT Signing Tests

    func testPSBTSigningWithMockLedger() async throws {
        let mockWallet = createMockLedgerWallet()
        try await mockWallet.connect()

        // Create test PSBT
        let psbt = createTestPSBT()

        // Sign with mock wallet
        let signedPSBT = try await mockWallet.signTransaction(
            psbt,
            paths: ["m/44'/0'/0'/0/0"]
        )

        // Verify signature added
        XCTAssertFalse(signedPSBT.inputs.isEmpty)
        XCTAssertFalse(signedPSBT.inputs[0].partialSigs.isEmpty)

        // Verify no private keys exposed
        let encoder = JSONEncoder()
        let signedData = try encoder.encode(signedPSBT)
        let signedString = String(data: signedData, encoding: .utf8) ?? ""

        XCTAssertFalse(signedString.contains("privateKey"))
        XCTAssertFalse(signedString.contains("xprv"))
        XCTAssertFalse(signedString.contains("WIF"))
    }

    func testMultisigPSBTSigning() async throws {
        // Test 2-of-3 multisig signing
        let cosigners = [
            createMockLedgerWallet(),
            createMockLedgerWallet(),
            createMockTrezorWallet()
        ]

        let psbt = createMultisigTestPSBT()

        // Sign with first two cosigners
        var signedPSBT = psbt
        for (index, cosigner) in cosigners.prefix(2).enumerated() {
            try await cosigner.connect()
            signedPSBT = try await cosigner.signTransaction(
                signedPSBT,
                paths: ["m/48'/0'/0'/2'/0/0"]
            )
        }

        // Verify we have 2 signatures
        let input = signedPSBT.inputs[0]
        XCTAssertEqual(input.partialSigs.count, 2)

        // Verify PSBT is ready for finalization
        XCTAssertTrue(hasRequiredSignatures(psbt: signedPSBT, requiredSigs: 2))
    }

    // MARK: - Hardware Wallet Communication Tests

    func testBluetoothCommunication() async throws {
        let mockWallet = createMockLedgerWallet()

        // Test connection state changes
        XCTAssertFalse(mockWallet.isConnected)

        try await mockWallet.connect()
        XCTAssertTrue(mockWallet.isConnected)

        // Test communication
        let publicKey = try await mockWallet.getPublicKey(path: "m/44'/0'/0'/0/0")
        XCTAssertNotNil(publicKey)

        try await mockWallet.disconnect()
        XCTAssertFalse(mockWallet.isConnected)
    }

    func testQRCodeCommunication() async throws {
        let mockWallet = createMockColdcardWallet()

        // Test QR code generation for PSBT
        let psbt = createTestPSBT()

        // Simulate QR code data
        let qrData = try mockWallet.generatePSBTQRCode(psbt)
        XCTAssertGreaterThan(qrData.count, 0)

        // Test QR code size limits
        let largePSBT = createLargePSBT()
        let animatedQRData = try mockWallet.generateAnimatedQRCodes(largePSBT)
        XCTAssertGreaterThan(animatedQRData.count, 1) // Should split into multiple frames
    }

    // MARK: - Security Tests

    func testHardwareWalletNeverExposesPrivateKeys() async throws {
        let mockWallet = createMockLedgerWallet()
        try await mockWallet.connect()

        // Request various operations
        let publicKey = try await mockWallet.getPublicKey(path: "m/44'/0'/0'/0/0")
        let deviceInfo = try await mockWallet.getDeviceInfo()
        let signedMessage = try await mockWallet.signMessage("test", path: "m/44'/0'/0'/0/0")

        // Verify no private key material in any response
        let responses = [
            try JSONEncoder().encode(publicKey),
            try JSONEncoder().encode(deviceInfo),
            signedMessage.data(using: .utf8) ?? Data()
        ]

        for response in responses {
            let responseString = String(data: response, encoding: .utf8) ?? ""
            XCTAssertFalse(responseString.contains("privateKey"))
            XCTAssertFalse(responseString.contains("xprv"))
            XCTAssertFalse(responseString.contains("WIF"))
            XCTAssertFalse(responseString.contains("secret"))
        }
    }

    func testHardwareWalletInputValidation() async throws {
        let mockWallet = createMockLedgerWallet()
        try await mockWallet.connect()

        // Test invalid derivation paths
        let invalidPaths = [
            "", // Empty
            "invalid", // Not BIP32 format
            "m/44'/0'/0'/0/999999999", // Extremely large index
            "m/44'/0'/0'/0/0/0/0/0/0/0", // Too deep
            "m/44'/-1'/0'/0/0", // Negative index
            "../../../../etc/passwd", // Path traversal attempt
            "m/44'/0'\0'/0'/0/0", // Null byte injection
        ]

        for invalidPath in invalidPaths {
            do {
                _ = try await mockWallet.getPublicKey(path: invalidPath)
                XCTFail("Should have rejected invalid path: \(invalidPath)")
            } catch {
                // Expected to fail
                XCTAssertTrue(error is HardwareWalletError)
            }
        }
    }

    func testHardwareWalletTimeout() async throws {
        let mockWallet = createMockSlowLedgerWallet() // Simulates slow responses
        try await mockWallet.connect()

        // Test operation timeout
        do {
            _ = try await mockWallet.getPublicKey(path: "m/44'/0'/0'/0/0")
            XCTFail("Should have timed out")
        } catch {
            XCTAssertTrue(error is HardwareWalletError)
        }
    }

    // MARK: - Hardware Wallet Manager Tests

    func testHardwareWalletManager() async throws {
        let manager = HardwareWalletManager()

        // Test device discovery
        try await manager.startDiscovery(type: .ledger)
        await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds

        // Mock should discover at least one device
        XCTAssertGreaterThan(manager.availableDevices.count, 0)

        // Test connection
        let device = manager.availableDevices.first!
        let wallet = try await manager.connect(to: device)
        XCTAssertNotNil(wallet)
        XCTAssertEqual(manager.connectedDevice?.id, device.id)

        // Test disconnection
        try await manager.disconnect()
        XCTAssertNil(manager.connectedDevice)
    }

    // MARK: - Error Handling Tests

    func testHardwareWalletErrors() async throws {
        let mockWallet = createMockErrorLedgerWallet()

        // Test connection failure
        do {
            try await mockWallet.connect()
            XCTFail("Should have failed to connect")
        } catch {
            XCTAssertEqual(error as? HardwareWalletError, .connectionFailed("Mock error"))
        }

        // Test device locked error
        let lockedWallet = createMockLockedLedgerWallet()
        do {
            _ = try await lockedWallet.getPublicKey(path: "m/44'/0'/0'/0/0")
            XCTFail("Should have failed with device locked")
        } catch {
            XCTAssertEqual(error as? HardwareWalletError, .deviceLocked)
        }

        // Test user cancellation
        let cancelWallet = createMockCancelLedgerWallet()
        do {
            _ = try await cancelWallet.signMessage("test", path: "m/44'/0'/0'/0/0")
            XCTFail("Should have been cancelled by user")
        } catch {
            XCTAssertEqual(error as? HardwareWalletError, .userCancelled)
        }
    }

    // MARK: - Helper Methods

    private func createMockLedgerWallet() -> MockLedgerWallet {
        let device = HardwareDevice(
            type: .ledger,
            name: "Mock Ledger",
            connectionType: .bluetooth,
            identifier: "mock-ledger"
        )
        return MockLedgerWallet(device: device)
    }

    private func createMockColdcardWallet() -> MockColdcardWallet {
        let device = HardwareDevice(
            type: .coldcard,
            name: "Mock Coldcard",
            connectionType: .qrCode,
            identifier: "mock-coldcard"
        )
        return MockColdcardWallet(device: device)
    }

    private func createMockTrezorWallet() -> MockTrezorWallet {
        let device = HardwareDevice(
            type: .trezor,
            name: "Mock Trezor",
            connectionType: .usb,
            identifier: "mock-trezor"
        )
        return MockTrezorWallet(device: device)
    }

    private func createMockSlowLedgerWallet() -> MockSlowLedgerWallet {
        let device = HardwareDevice(
            type: .ledger,
            name: "Slow Mock Ledger",
            connectionType: .bluetooth,
            identifier: "slow-ledger"
        )
        return MockSlowLedgerWallet(device: device)
    }

    private func createMockErrorLedgerWallet() -> MockErrorLedgerWallet {
        let device = HardwareDevice(
            type: .ledger,
            name: "Error Mock Ledger",
            connectionType: .bluetooth,
            identifier: "error-ledger"
        )
        return MockErrorLedgerWallet(device: device)
    }

    private func createMockLockedLedgerWallet() -> MockLockedLedgerWallet {
        let device = HardwareDevice(
            type: .ledger,
            name: "Locked Mock Ledger",
            connectionType: .bluetooth,
            identifier: "locked-ledger"
        )
        return MockLockedLedgerWallet(device: device)
    }

    private func createMockCancelLedgerWallet() -> MockCancelLedgerWallet {
        let device = HardwareDevice(
            type: .ledger,
            name: "Cancel Mock Ledger",
            connectionType: .bluetooth,
            identifier: "cancel-ledger"
        )
        return MockCancelLedgerWallet(device: device)
    }

    private func createTestPSBT() -> PSBT {
        return PSBT(
            version: 2,
            inputs: [
                PSBTInput(
                    previousTxid: Data(repeating: 1, count: 32),
                    previousOutputIndex: 0,
                    sequence: 0xfffffffd,
                    amount: 100000000
                )
            ],
            outputs: [
                PSBTOutput(
                    amount: 99000000,
                    scriptPubKey: Data(hex: "0014751e76e8199196d454941c45d1b3a323f1433bd6")
                )
            ],
            globalData: [:]
        )
    }

    private func createMultisigTestPSBT() -> PSBT {
        return PSBT(
            version: 2,
            inputs: [
                PSBTInput(
                    previousTxid: Data(repeating: 2, count: 32),
                    previousOutputIndex: 0,
                    sequence: 0xfffffffd,
                    amount: 100000000,
                    witnessScript: Data(hex: "52210279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f8179821021f2f6e1e50cb6a953935c3601284925decd3fd21bc4d4e0fee2a43e571c2d57aa52ae")
                )
            ],
            outputs: [
                PSBTOutput(
                    amount: 99000000,
                    scriptPubKey: Data(hex: "0020751e76e8199196d454941c45d1b3a323f1433bd6751e76e8199196d454941c45")
                )
            ],
            globalData: [:]
        )
    }

    private func createLargePSBT() -> PSBT {
        // Create PSBT with many inputs/outputs to test QR code splitting
        let inputs = (0..<50).map { i in
            PSBTInput(
                previousTxid: Data(repeating: UInt8(i), count: 32),
                previousOutputIndex: UInt32(i),
                sequence: 0xfffffffd,
                amount: 1000000
            )
        }

        let outputs = (0..<50).map { i in
            PSBTOutput(
                amount: 900000,
                scriptPubKey: Data(repeating: UInt8(i + 100), count: 25)
            )
        }

        return PSBT(
            version: 2,
            inputs: inputs,
            outputs: outputs,
            globalData: [:]
        )
    }

    private func hasRequiredSignatures(psbt: PSBT, requiredSigs: Int) -> Bool {
        for input in psbt.inputs {
            if input.partialSigs.count < requiredSigs {
                return false
            }
        }
        return true
    }
}

// MARK: - Mock Hardware Wallet Implementations

class MockLedgerWallet: HardwareWalletProtocol {
    let name: String
    var isConnected = false
    let supportedNetworks: [BitcoinNetwork] = [.mainnet, .testnet]
    let supportedScriptTypes: [ScriptType] = [.p2pkh, .p2sh, .p2wpkh, .p2wsh]

    private let device: HardwareDevice

    init(device: HardwareDevice) {
        self.device = device
        self.name = device.name
    }

    func connect() async throws {
        isConnected = true
    }

    func disconnect() async throws {
        isConnected = false
    }

    func getPublicKey(path: String) async throws -> PublicKey {
        guard isConnected else { throw HardwareWalletError.connectionFailed("Not connected") }
        guard isValidPath(path) else { throw HardwareWalletError.invalidResponse }

        return PublicKey(
            hex: "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798",
            xpub: "tpubDDUfwu3sXGbgMjEJ8LKf4yNBUcW1uLXA4qXz6jzUF7LPqV3JN9F5ZsGjWr4",
            derivationPath: path
        )
    }

    func signTransaction(_ psbt: PSBT, paths: [String]) async throws -> PSBT {
        guard isConnected else { throw HardwareWalletError.connectionFailed("Not connected") }

        var signedPSBT = psbt
        let mockSignature = Data(repeating: 0x30, count: 71) // Mock DER signature

        for i in 0..<signedPSBT.inputs.count {
            if i < paths.count {
                let publicKeyHex = "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798"
                signedPSBT.inputs[i].partialSigs[publicKeyHex] = mockSignature
            }
        }

        return signedPSBT
    }

    func signMessage(_ message: String, path: String) async throws -> String {
        guard isConnected else { throw HardwareWalletError.connectionFailed("Not connected") }
        let mockSignature = Data(repeating: 0x1b, count: 65)
        return mockSignature.base64EncodedString()
    }

    func getDeviceInfo() async throws -> HardwareDeviceInfo {
        return HardwareDeviceInfo(
            model: "Mock Ledger Nano",
            firmwareVersion: "2.1.0",
            serialNumber: device.identifier,
            isInitialized: true,
            isLocked: false,
            features: [.bitcoin, .segwit, .multisig]
        )
    }

    func checkFirmwareVersion() async throws -> FirmwareStatus {
        return .upToDate
    }

    private func isValidPath(_ path: String) -> Bool {
        let pattern = #"^m(/\d+'?)*$"#
        return path.range(of: pattern, options: .regularExpression) != nil
    }
}

class MockColdcardWallet: HardwareWalletProtocol {
    let name: String
    let isConnected = true // Always connected for QR
    let supportedNetworks: [BitcoinNetwork] = [.mainnet, .testnet]
    let supportedScriptTypes: [ScriptType] = [.p2pkh, .p2sh, .p2wpkh, .p2wsh]

    private let device: HardwareDevice

    init(device: HardwareDevice) {
        self.device = device
        self.name = device.name
    }

    func connect() async throws {
        // Always connected for QR-based
    }

    func disconnect() async throws {
        // No disconnection for QR-based
    }

    func getPublicKey(path: String) async throws -> PublicKey {
        return PublicKey(
            hex: "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798",
            xpub: "tpubDDUfwu3sXGbgMjEJ8LKf4yNBUcW1uLXA4qXz6jzUF7LPqV3JN9F5ZsGjWr4",
            derivationPath: path
        )
    }

    func signTransaction(_ psbt: PSBT, paths: [String]) async throws -> PSBT {
        // Simulate QR code signing workflow
        var signedPSBT = psbt
        let mockSignature = Data(repeating: 0x30, count: 71)

        for i in 0..<signedPSBT.inputs.count {
            if i < paths.count {
                let publicKeyHex = "0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798"
                signedPSBT.inputs[i].partialSigs[publicKeyHex] = mockSignature
            }
        }

        return signedPSBT
    }

    func signMessage(_ message: String, path: String) async throws -> String {
        let mockSignature = Data(repeating: 0x1b, count: 65)
        return mockSignature.base64EncodedString()
    }

    func getDeviceInfo() async throws -> HardwareDeviceInfo {
        return HardwareDeviceInfo(
            model: "Mock Coldcard",
            firmwareVersion: "Unknown",
            serialNumber: device.identifier,
            isInitialized: true,
            isLocked: false,
            features: [.bitcoin, .segwit, .multisig, .passphrases]
        )
    }

    func checkFirmwareVersion() async throws -> FirmwareStatus {
        return .upToDate
    }

    func generatePSBTQRCode(_ psbt: PSBT) throws -> Data {
        let encoder = JSONEncoder()
        return try encoder.encode(psbt)
    }

    func generateAnimatedQRCodes(_ psbt: PSBT) throws -> [Data] {
        let psbtData = try generatePSBTQRCode(psbt)
        let chunkSize = 200
        var chunks: [Data] = []

        for i in stride(from: 0, to: psbtData.count, by: chunkSize) {
            let end = min(i + chunkSize, psbtData.count)
            chunks.append(psbtData.subdata(in: i..<end))
        }

        return chunks
    }
}

// Additional mock classes for different test scenarios
class MockTrezorWallet: MockLedgerWallet {}

class MockSlowLedgerWallet: MockLedgerWallet {
    override func getPublicKey(path: String) async throws -> PublicKey {
        // Simulate very slow response
        try await Task.sleep(nanoseconds: 10_000_000_000) // 10 seconds
        return try await super.getPublicKey(path: path)
    }
}

class MockErrorLedgerWallet: MockLedgerWallet {
    override func connect() async throws {
        throw HardwareWalletError.connectionFailed("Mock error")
    }
}

class MockLockedLedgerWallet: MockLedgerWallet {
    override func getPublicKey(path: String) async throws -> PublicKey {
        throw HardwareWalletError.deviceLocked
    }
}

class MockCancelLedgerWallet: MockLedgerWallet {
    override func signMessage(_ message: String, path: String) async throws -> String {
        throw HardwareWalletError.userCancelled
    }
}