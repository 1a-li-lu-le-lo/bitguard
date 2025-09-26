//
//  LedgerWallet.swift
//  BitGuard
//
//  Ledger hardware wallet implementation
//

import Foundation
import CoreBluetooth
import Combine

// MARK: - Ledger Wallet Implementation

public class LedgerWallet: NSObject, HardwareWalletProtocol {

    // MARK: - Properties

    public let name: String
    public private(set) var isConnected: Bool = false
    public let supportedNetworks: [BitcoinNetwork] = [.mainnet, .testnet]
    public let supportedScriptTypes: [ScriptType] = [.p2pkh, .p2sh, .p2wpkh, .p2wsh]

    private let device: HardwareDevice
    private var centralManager: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var btcAppCharacteristic: CBCharacteristic?

    private let btcServiceUUID = CBUUID(string: "13D63400-2C97-0004-0001-4C6564676572")
    private let btcCharUUID = CBUUID(string: "13D63400-2C97-0004-0002-4C6564676572")

    private var connectionContinuation: CheckedContinuation<Void, Error>?
    private var responseContinuation: CheckedContinuation<Data, Error>?
    private var responseBuffer = Data()

    // MARK: - Initialization

    public init(device: HardwareDevice) {
        self.device = device
        self.name = device.name
        super.init()
    }

    // MARK: - HardwareWalletProtocol

    public func connect() async throws {
        centralManager = CBCentralManager(delegate: self, queue: nil)

        // Wait for Bluetooth to be ready
        try await waitForBluetoothReady()

        // Find and connect to the device
        let peripherals = centralManager?.retrievePeripherals(withIdentifiers: [UUID(uuidString: device.identifier)!])
        guard let peripheral = peripherals?.first else {
            throw HardwareWalletError.deviceNotFound
        }

        self.peripheral = peripheral
        peripheral.delegate = self

        // Connect to peripheral
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            self.connectionContinuation = continuation
            centralManager?.connect(peripheral, options: nil)
        }

        isConnected = true
    }

    public func disconnect() async throws {
        if let peripheral = peripheral {
            centralManager?.cancelPeripheralConnection(peripheral)
        }
        isConnected = false
        self.peripheral = nil
        self.centralManager = nil
    }

    public func getPublicKey(path: String) async throws -> PublicKey {
        let command = createGetPublicKeyCommand(path: path)
        let response = try await sendCommand(command)
        return try parsePublicKeyResponse(response)
    }

    public func signTransaction(_ psbt: PSBT, paths: [String]) async throws -> PSBT {
        // Start signing session
        let startCommand = createStartSigningCommand(psbt: psbt)
        _ = try await sendCommand(startCommand)

        var signedPSBT = psbt

        // Sign each input
        for (index, input) in psbt.inputs.enumerated() {
            guard index < paths.count else { continue }

            let signCommand = createSignInputCommand(
                psbt: psbt,
                inputIndex: index,
                path: paths[index]
            )

            let response = try await sendCommand(signCommand)
            let signature = try parseSignatureResponse(response)

            // Add signature to PSBT
            signedPSBT.inputs[index].partialSigs[Data()] = signature
        }

        // Finalize signing session
        let finalizeCommand = createFinalizeSigningCommand()
        _ = try await sendCommand(finalizeCommand)

        return signedPSBT
    }

    public func signMessage(_ message: String, path: String) async throws -> String {
        let command = createSignMessageCommand(message: message, path: path)
        let response = try await sendCommand(command)
        return try parseSignedMessageResponse(response)
    }

    public func getDeviceInfo() async throws -> HardwareDeviceInfo {
        let command = createGetDeviceInfoCommand()
        let response = try await sendCommand(command)
        return try parseDeviceInfoResponse(response)
    }

    public func checkFirmwareVersion() async throws -> FirmwareStatus {
        let deviceInfo = try await getDeviceInfo()
        let currentVersion = deviceInfo.firmwareVersion

        // Check against known minimum versions
        let minVersion = "2.1.0"
        if compareVersions(currentVersion, minVersion) < 0 {
            return .updateRequired(version: minVersion)
        }

        // Check for recommended updates
        let recommendedVersion = "2.2.0"
        if compareVersions(currentVersion, recommendedVersion) < 0 {
            return .updateAvailable(version: recommendedVersion)
        }

        return .upToDate
    }

    // MARK: - APDU Commands

    private func createGetPublicKeyCommand(path: String) -> Data {
        // BTC app GET_WALLET_PUBLIC_KEY command
        var apdu = Data([0xE0, 0x40, 0x00, 0x00])

        // Parse BIP32 path
        let pathComponents = parseBIP32Path(path)
        apdu.append(UInt8(pathComponents.count * 4))

        for component in pathComponents {
            apdu.append(contentsOf: component.bigEndianBytes)
        }

        return apdu
    }

    private func createStartSigningCommand(psbt: PSBT) -> Data {
        // Start transaction signing
        var apdu = Data([0xE0, 0x44, 0x00, 0x00])

        // Add transaction metadata
        let metadata = createTransactionMetadata(psbt: psbt)
        apdu.append(UInt8(metadata.count))
        apdu.append(metadata)

        return apdu
    }

    private func createSignInputCommand(psbt: PSBT, inputIndex: Int, path: String) -> Data {
        // Sign specific input
        var apdu = Data([0xE0, 0x44, 0x80, 0x00])

        // Add input index
        apdu.append(contentsOf: UInt32(inputIndex).bigEndianBytes)

        // Add BIP32 path
        let pathComponents = parseBIP32Path(path)
        apdu.append(UInt8(pathComponents.count * 4))
        for component in pathComponents {
            apdu.append(contentsOf: component.bigEndianBytes)
        }

        // Add input data
        let inputData = serializeInput(psbt.inputs[inputIndex])
        apdu.append(contentsOf: UInt32(inputData.count).bigEndianBytes)
        apdu.append(inputData)

        return apdu
    }

    private func createFinalizeSigningCommand() -> Data {
        // Finalize signing session
        return Data([0xE0, 0x44, 0x00, 0x80])
    }

    private func createSignMessageCommand(message: String, path: String) -> Data {
        // Sign message command
        var apdu = Data([0xE0, 0x4E, 0x00, 0x00])

        // Add BIP32 path
        let pathComponents = parseBIP32Path(path)
        apdu.append(UInt8(pathComponents.count * 4))
        for component in pathComponents {
            apdu.append(contentsOf: component.bigEndianBytes)
        }

        // Add message
        let messageData = message.data(using: .utf8) ?? Data()
        apdu.append(contentsOf: UInt32(messageData.count).bigEndianBytes)
        apdu.append(messageData)

        return apdu
    }

    private func createGetDeviceInfoCommand() -> Data {
        // Get app version command
        return Data([0xE0, 0xC4, 0x00, 0x00, 0x00])
    }

    // MARK: - Response Parsing

    private func parsePublicKeyResponse(_ response: Data) throws -> PublicKey {
        guard response.count >= 65 else {
            throw HardwareWalletError.invalidResponse
        }

        let publicKeyData = response.prefix(33)
        let chainCode = response.subdata(in: 33..<65)

        // Extract xpub if provided
        var xpub = ""
        if response.count > 65 {
            let xpubLength = Int(response[65])
            if response.count >= 66 + xpubLength {
                xpub = String(data: response.subdata(in: 66..<(66+xpubLength)), encoding: .ascii) ?? ""
            }
        }

        return PublicKey(
            hex: publicKeyData.hexString,
            xpub: xpub,
            derivationPath: "",
            chainCode: chainCode.hexString
        )
    }

    private func parseSignatureResponse(_ response: Data) throws -> Data {
        guard response.count >= 64 else {
            throw HardwareWalletError.invalidResponse
        }

        // DER encode the signature
        return createDERSignature(from: response)
    }

    private func parseSignedMessageResponse(_ response: Data) throws -> String {
        guard response.count >= 64 else {
            throw HardwareWalletError.invalidResponse
        }

        // Return base64 encoded signature
        return response.base64EncodedString()
    }

    private func parseDeviceInfoResponse(_ response: Data) throws -> HardwareDeviceInfo {
        guard response.count >= 4 else {
            throw HardwareWalletError.invalidResponse
        }

        let majorVersion = response[0]
        let minorVersion = response[1]
        let patchVersion = response[2]
        let flags = response[3]

        let firmwareVersion = "\(majorVersion).\(minorVersion).\(patchVersion)"
        let isInitialized = (flags & 0x01) != 0
        let isLocked = (flags & 0x02) != 0

        var features = Set<HardwareFeature>()
        features.insert(.bitcoin)
        features.insert(.segwit)
        if majorVersion >= 2 {
            features.insert(.taproot)
        }
        features.insert(.multisig)
        features.insert(.passphrases)

        return HardwareDeviceInfo(
            model: "Ledger Nano",
            firmwareVersion: firmwareVersion,
            serialNumber: device.identifier,
            isInitialized: isInitialized,
            isLocked: isLocked,
            features: features
        )
    }

    // MARK: - Helper Methods

    private func sendCommand(_ command: Data) async throws -> Data {
        guard let characteristic = btcAppCharacteristic else {
            throw HardwareWalletError.connectionFailed("BTC app not connected")
        }

        // Clear response buffer
        responseBuffer = Data()

        // Send command via Bluetooth
        peripheral?.writeValue(command, for: characteristic, type: .withResponse)

        // Wait for response
        return try await withCheckedThrowingContinuation { continuation in
            self.responseContinuation = continuation

            // Set timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
                if let continuation = self?.responseContinuation {
                    self?.responseContinuation = nil
                    continuation.resume(throwing: HardwareWalletError.connectionFailed("Command timeout"))
                }
            }
        }
    }

    private func parseBIP32Path(_ path: String) -> [UInt32] {
        let components = path
            .replacingOccurrences(of: "m/", with: "")
            .split(separator: "/")

        return components.compactMap { component in
            let isHardened = component.hasSuffix("'") || component.hasSuffix("h")
            let value = String(component.filter { $0.isNumber })
            guard let index = UInt32(value) else { return nil }
            return isHardened ? (index | 0x80000000) : index
        }
    }

    private func createTransactionMetadata(psbt: PSBT) -> Data {
        var metadata = Data()

        // Version
        metadata.append(contentsOf: UInt32(2).littleEndianBytes)

        // Number of inputs
        metadata.append(contentsOf: UInt32(psbt.inputs.count).littleEndianBytes)

        // Number of outputs
        metadata.append(contentsOf: UInt32(psbt.outputs.count).littleEndianBytes)

        // Lock time
        metadata.append(contentsOf: UInt32(0).littleEndianBytes)

        return metadata
    }

    private func serializeInput(_ input: PSBTInput) -> Data {
        var data = Data()

        // Previous transaction hash
        if let txid = input.previousTxid {
            data.append(txid)
        } else {
            data.append(Data(repeating: 0, count: 32))
        }

        // Previous output index
        data.append(contentsOf: (input.previousOutputIndex ?? 0).littleEndianBytes)

        // Script signature (empty for unsigned)
        data.append(0x00)

        // Sequence
        data.append(contentsOf: UInt32(0xfffffffd).littleEndianBytes)

        return data
    }

    private func createDERSignature(from signature: Data) -> Data {
        let r = signature.prefix(32)
        let s = signature.suffix(32)

        var der = Data([0x30]) // DER sequence tag

        // Calculate total length
        let rLength = r.count + (r[0] >= 0x80 ? 1 : 0)
        let sLength = s.count + (s[0] >= 0x80 ? 1 : 0)
        let totalLength = 2 + rLength + 2 + sLength

        der.append(UInt8(totalLength))

        // R component
        der.append(0x02) // Integer tag
        if r[0] >= 0x80 {
            der.append(UInt8(r.count + 1))
            der.append(0x00)
        } else {
            der.append(UInt8(r.count))
        }
        der.append(r)

        // S component
        der.append(0x02) // Integer tag
        if s[0] >= 0x80 {
            der.append(UInt8(s.count + 1))
            der.append(0x00)
        } else {
            der.append(UInt8(s.count))
        }
        der.append(s)

        // Add SIGHASH_ALL
        der.append(0x01)

        return der
    }

    private func compareVersions(_ version1: String, _ version2: String) -> Int {
        let v1Components = version1.split(separator: ".").compactMap { Int($0) }
        let v2Components = version2.split(separator: ".").compactMap { Int($0) }

        for i in 0..<max(v1Components.count, v2Components.count) {
            let v1 = i < v1Components.count ? v1Components[i] : 0
            let v2 = i < v2Components.count ? v2Components[i] : 0

            if v1 < v2 { return -1 }
            if v1 > v2 { return 1 }
        }

        return 0
    }

    private func waitForBluetoothReady() async throws {
        // Wait for Bluetooth to be powered on
        try await Task.sleep(nanoseconds: 500_000_000)
    }
}

// MARK: - CBCentralManagerDelegate

extension LedgerWallet: CBCentralManagerDelegate {

    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            connectionContinuation?.resume()
            connectionContinuation = nil
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([btcServiceUUID])
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connectionContinuation?.resume(throwing: error ?? HardwareWalletError.connectionFailed("Unknown error"))
        connectionContinuation = nil
    }
}

// MARK: - CBPeripheralDelegate

extension LedgerWallet: CBPeripheralDelegate {

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil,
              let service = peripheral.services?.first(where: { $0.uuid == btcServiceUUID }) else {
            connectionContinuation?.resume(throwing: HardwareWalletError.connectionFailed("BTC app not found"))
            connectionContinuation = nil
            return
        }

        peripheral.discoverCharacteristics([btcCharUUID], for: service)
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil,
              let characteristic = service.characteristics?.first(where: { $0.uuid == btcCharUUID }) else {
            connectionContinuation?.resume(throwing: HardwareWalletError.connectionFailed("BTC characteristic not found"))
            connectionContinuation = nil
            return
        }

        btcAppCharacteristic = characteristic
        peripheral.setNotifyValue(true, for: characteristic)

        connectionContinuation?.resume()
        connectionContinuation = nil
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let value = characteristic.value else {
            responseContinuation?.resume(throwing: error ?? HardwareWalletError.invalidResponse)
            responseContinuation = nil
            return
        }

        responseBuffer.append(value)

        // Check if response is complete (simplified - real implementation would check APDU status)
        if responseBuffer.count >= 2 {
            let statusWord = responseBuffer.suffix(2)
            if statusWord == Data([0x90, 0x00]) {
                // Success - return data without status word
                let responseData = responseBuffer.prefix(responseBuffer.count - 2)
                responseContinuation?.resume(returning: responseData)
                responseContinuation = nil
            }
        }
    }
}

// MARK: - Extensions

extension UInt32 {
    var littleEndianBytes: [UInt8] {
        return withUnsafeBytes(of: self.littleEndian) { Array($0) }
    }

    var bigEndianBytes: [UInt8] {
        return withUnsafeBytes(of: self.bigEndian) { Array($0) }
    }
}