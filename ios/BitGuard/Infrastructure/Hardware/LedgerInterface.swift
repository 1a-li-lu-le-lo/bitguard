//
//  LedgerInterface.swift
//  BitGuard
//
//  Ledger hardware wallet implementation.
//

import Foundation
import CoreBluetooth
import CryptoKit

// MARK: - Ledger Wallet Implementation

public class LedgerWallet: NSObject, HardwareWalletProtocol {

    // MARK: - Properties

    public let deviceType: HardwareWalletType
    public private(set) var isConnected: Bool = false
    public private(set) var deviceInfo: HardwareDeviceInfo?

    private var centralManager: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?

    private var connectionContinuation: CheckedContinuation<Void, Error>?
    private var responseContinuation: CheckedContinuation<Data, Error>?
    private var responseBuffer = Data()

    // Ledger Service UUIDs
    private let ledgerServiceUUID = CBUUID(string: "13D63400-2C97-0004-0000-4C6564676572")
    private let writeCharacteristicUUID = CBUUID(string: "13D63400-2C97-0004-0002-4C6564676572")
    private let notifyCharacteristicUUID = CBUUID(string: "13D63400-2C97-0004-0001-4C6564676572")

    // MARK: - Initialization

    public init(deviceType: HardwareWalletType) {
        self.deviceType = deviceType
        super.init()
    }

    // MARK: - HardwareWalletProtocol

    public func connect() async throws {
        guard !isConnected else { return }

        return try await withCheckedThrowingContinuation { continuation in
            self.connectionContinuation = continuation

            DispatchQueue.main.async {
                self.centralManager = CBCentralManager(delegate: self, queue: .main)
            }
        }
    }

    public func disconnect() async throws {
        guard let peripheral = peripheral else { return }

        centralManager?.cancelPeripheralConnection(peripheral)
        self.peripheral = nil
        self.isConnected = false
        self.writeCharacteristic = nil
        self.notifyCharacteristic = nil
    }

    public func getPublicKey(derivationPath: String) async throws -> PublicKey {
        guard isConnected else {
            throw HardwareWalletError.notConnected
        }

        let command = try buildGetPublicKeyCommand(path: derivationPath)
        let response = try await sendCommand(command)
        return try parsePublicKeyResponse(response)
    }

    public func signTransaction(_ psbt: PSBT) async throws -> PSBT {
        guard isConnected else {
            throw HardwareWalletError.notConnected
        }

        // Start signing process
        try await startTransactionSigning()

        var signedPSBT = psbt

        // Sign each input
        for (index, input) in psbt.inputs.enumerated() {
            if let witnessUtxo = input.witnessUtxo {
                let signature = try await signInput(
                    index: index,
                    amount: witnessUtxo.amount,
                    scriptPubKey: witnessUtxo.scriptPubKey
                )

                // Add signature to PSBT
                let psbtSignature = PSBTSignature(
                    publicKey: Data(),  // Would get from device
                    signature: signature,
                    sighashType: .all
                )
                signedPSBT.inputs[index].signatures.append(psbtSignature)
            }
        }

        return signedPSBT
    }

    public func signMessage(_ message: String) async throws -> Data {
        guard isConnected else {
            throw HardwareWalletError.notConnected
        }

        let command = try buildSignMessageCommand(message: message)
        let response = try await sendCommand(command)
        return try parseSignatureResponse(response)
    }

    public func displayAddress(_ address: String, derivationPath: String) async throws -> Bool {
        guard isConnected else {
            throw HardwareWalletError.notConnected
        }

        let command = try buildDisplayAddressCommand(
            address: address,
            path: derivationPath
        )
        let response = try await sendCommand(command)
        return try parseDisplayResponse(response)
    }

    public func getXpub(derivationPath: String) async throws -> String {
        let publicKey = try await getPublicKey(derivationPath: derivationPath)
        return publicKey.xpub
    }

    public func wipeDevice() async throws {
        // Not supported via Bluetooth
        throw HardwareWalletError.unsupportedOperation
    }

    // MARK: - Private Methods

    private func sendCommand(_ command: Data) async throws -> Data {
        guard let writeCharacteristic = writeCharacteristic,
              let peripheral = peripheral else {
            throw HardwareWalletError.notConnected
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.responseContinuation = continuation
            self.responseBuffer = Data()

            // Send command to device
            peripheral.writeValue(
                command,
                for: writeCharacteristic,
                type: .withResponse
            )

            // Set timeout
            Task {
                try await Task.sleep(nanoseconds: 30_000_000_000)  // 30 seconds
                if let cont = self.responseContinuation {
                    self.responseContinuation = nil
                    cont.resume(throwing: HardwareWalletError.timeout)
                }
            }
        }
    }

    private func startTransactionSigning() async throws {
        // Implementation for starting transaction signing session
        let command = Data([0xe0, 0x04, 0x00, 0x00])  // Start signing
        _ = try await sendCommand(command)
    }

    private func signInput(index: Int, amount: UInt64, scriptPubKey: Data) async throws -> Data {
        // Build command for signing specific input
        var command = Data([0xe0, 0x04, 0x80, 0x00])  // Sign input
        command.append(UInt8(index))
        command.append(contentsOf: withUnsafeBytes(of: amount.littleEndian) { Data($0) })
        command.append(scriptPubKey)

        let response = try await sendCommand(command)
        return try parseSignatureResponse(response)
    }

    // MARK: - Command Building

    private func buildGetPublicKeyCommand(path: String) throws -> Data {
        // Parse derivation path
        let components = path.split(separator: "/").compactMap { component -> UInt32? in
            var value = String(component)
            let hardened = value.hasSuffix("'")
            if hardened {
                value = String(value.dropLast())
            }
            guard let num = UInt32(value) else { return nil }
            return hardened ? num | 0x80000000 : num
        }

        // Build APDU command
        var command = Data([0xe0, 0x40, 0x00, 0x00])  // CLA INS P1 P2
        command.append(UInt8(1 + components.count * 4))  // Length
        command.append(UInt8(components.count))  // Path length

        for component in components {
            command.append(contentsOf: withUnsafeBytes(of: component.bigEndian) { Data($0) })
        }

        return command
    }

    private func buildSignMessageCommand(message: String) throws -> Data {
        guard let messageData = message.data(using: .utf8) else {
            throw HardwareWalletError.invalidResponse
        }

        var command = Data([0xe0, 0x4e, 0x00, 0x00])  // Sign message
        command.append(UInt8(messageData.count))
        command.append(messageData)

        return command
    }

    private func buildDisplayAddressCommand(address: String, path: String) throws -> Data {
        // Similar to getPublicKey but with display flag
        var command = try buildGetPublicKeyCommand(path: path)
        command[2] = 0x01  // Set P1 to display
        return command
    }

    // MARK: - Response Parsing

    private func parsePublicKeyResponse(_ response: Data) throws -> PublicKey {
        guard response.count >= 65 else {
            throw HardwareWalletError.invalidResponse
        }

        // Extract public key (65 bytes) and chain code (32 bytes)
        let publicKeyData = response[0..<65]
        let chainCode = response.count > 65 ? response[65..<97] : Data()

        // Build xpub (simplified)
        let xpub = "xpub..." // Would build actual xpub

        return PublicKey(
            hex: publicKeyData.hexString,
            xpub: xpub,
            derivationPath: ""
        )
    }

    private func parseSignatureResponse(_ response: Data) throws -> Data {
        guard response.count >= 64 else {
            throw HardwareWalletError.invalidResponse
        }

        // Extract signature
        return response[0..<64]
    }

    private func parseDisplayResponse(_ response: Data) throws -> Bool {
        // Check if user confirmed on device
        return response.first == 0x90
    }
}

// MARK: - CBCentralManagerDelegate

extension LedgerWallet: CBCentralManagerDelegate {

    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            // Start scanning for Ledger devices
            central.scanForPeripherals(
                withServices: [ledgerServiceUUID],
                options: nil
            )

        case .poweredOff, .unauthorized, .unsupported:
            connectionContinuation?.resume(
                throwing: HardwareWalletError.bluetoothUnavailable
            )
            connectionContinuation = nil

        default:
            break
        }
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        // Found a Ledger device
        self.peripheral = peripheral
        peripheral.delegate = self
        central.stopScan()
        central.connect(peripheral, options: nil)
    }

    public func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        // Connected, discover services
        peripheral.discoverServices([ledgerServiceUUID])
    }

    public func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        connectionContinuation?.resume(
            throwing: HardwareWalletError.connectionFailed(
                error?.localizedDescription ?? "Unknown error"
            )
        )
        connectionContinuation = nil
    }
}

// MARK: - CBPeripheralDelegate

extension LedgerWallet: CBPeripheralDelegate {

    public func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverServices error: Error?
    ) {
        guard let service = peripheral.services?.first(
            where: { $0.uuid == ledgerServiceUUID }
        ) else {
            connectionContinuation?.resume(
                throwing: HardwareWalletError.deviceNotFound
            )
            connectionContinuation = nil
            return
        }

        peripheral.discoverCharacteristics(
            [writeCharacteristicUUID, notifyCharacteristicUUID],
            for: service
        )
    }

    public func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == writeCharacteristicUUID {
                writeCharacteristic = characteristic
            } else if characteristic.uuid == notifyCharacteristicUUID {
                notifyCharacteristic = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }

        // Check if we have both characteristics
        if writeCharacteristic != nil && notifyCharacteristic != nil {
            isConnected = true
            deviceInfo = HardwareDeviceInfo(
                model: deviceType.displayName,
                firmwareVersion: "Unknown",
                isInitialized: true,
                isLocked: false,
                features: [.segwit, .multisig, .psbt]
            )
            connectionContinuation?.resume()
            connectionContinuation = nil
        }
    }

    public func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == notifyCharacteristicUUID,
              let value = characteristic.value else { return }

        // Append to response buffer
        responseBuffer.append(value)

        // Check if response is complete (simplified)
        if responseBuffer.count >= 2 {
            let statusCode = responseBuffer.suffix(2)
            if statusCode == Data([0x90, 0x00]) {  // Success
                responseContinuation?.resume(returning: responseBuffer)
                responseContinuation = nil
                responseBuffer = Data()
            }
        }
    }
}

// MARK: - Helper Extensions

extension Data {
    var hexString: String {
        return map { String(format: "%02x", $0) }.joined()
    }
}