//
//  HardwareWalletProtocol.swift
//  BitGuard
//
//  Protocol definitions for hardware wallet integration.
//

import Foundation
import CoreBluetooth
import CoreNFC

// MARK: - Hardware Wallet Protocol

public protocol HardwareWalletProtocol {
    var deviceType: HardwareWalletType { get }
    var isConnected: Bool { get }
    var deviceInfo: HardwareDeviceInfo? { get }

    func connect() async throws
    func disconnect() async throws
    func getPublicKey(derivationPath: String) async throws -> PublicKey
    func signTransaction(_ psbt: PSBT) async throws -> PSBT
    func signMessage(_ message: String) async throws -> Data
    func displayAddress(_ address: String, derivationPath: String) async throws -> Bool
    func getXpub(derivationPath: String) async throws -> String
    func wipeDevice() async throws
}

// MARK: - Hardware Wallet Types

public enum HardwareWalletType: String, CaseIterable {
    case ledgerNanoX = "ledger_nano_x"
    case ledgerNanoS = "ledger_nano_s"
    case ledgerStax = "ledger_stax"
    case trezorModelT = "trezor_model_t"
    case trezorModelOne = "trezor_model_one"
    case coldcard = "coldcard"
    case bitbox = "bitbox"
    case keystone = "keystone"
    case yubikey = "yubikey"

    public var displayName: String {
        switch self {
        case .ledgerNanoX: return "Ledger Nano X"
        case .ledgerNanoS: return "Ledger Nano S"
        case .ledgerStax: return "Ledger Stax"
        case .trezorModelT: return "Trezor Model T"
        case .trezorModelOne: return "Trezor Model One"
        case .coldcard: return "Coldcard"
        case .bitbox: return "BitBox"
        case .keystone: return "Keystone"
        case .yubikey: return "YubiKey"
        }
    }

    public var connectionType: ConnectionType {
        switch self {
        case .ledgerNanoX, .ledgerStax:
            return .bluetooth
        case .coldcard, .keystone:
            return .qrCode
        case .yubikey:
            return .nfc
        case .ledgerNanoS, .trezorModelT, .trezorModelOne, .bitbox:
            return .usb
        }
    }

    public var supportsPSBT: Bool {
        switch self {
        case .coldcard, .keystone, .bitbox:
            return true
        default:
            return true  // Most modern hardware wallets support PSBT
        }
    }
}

// MARK: - Connection Types

public enum ConnectionType {
    case bluetooth
    case usb
    case nfc
    case qrCode
}

// MARK: - Device Info

public struct HardwareDeviceInfo {
    public let model: String
    public let firmwareVersion: String
    public let serialNumber: String?
    public let isInitialized: Bool
    public let isLocked: Bool
    public let batteryLevel: Int?
    public let features: Set<HardwareFeature>

    public init(
        model: String,
        firmwareVersion: String,
        serialNumber: String? = nil,
        isInitialized: Bool,
        isLocked: Bool,
        batteryLevel: Int? = nil,
        features: Set<HardwareFeature> = []
    ) {
        self.model = model
        self.firmwareVersion = firmwareVersion
        self.serialNumber = serialNumber
        self.isInitialized = isInitialized
        self.isLocked = isLocked
        self.batteryLevel = batteryLevel
        self.features = features
    }
}

// MARK: - Hardware Features

public enum HardwareFeature: String {
    case segwit
    case taproot
    case multisig
    case psbt
    case messageSign
    case u2f
    case webauthn
}

// MARK: - Hardware Wallet Manager

public protocol HardwareWalletManagerProtocol {
    func scanForDevices() async throws -> [HardwareDevice]
    func connect(to device: HardwareDevice) async throws -> any HardwareWalletProtocol
    func disconnect(from device: HardwareDevice) async throws
    func getConnectedDevices() -> [HardwareDevice]
}

public struct HardwareDevice: Identifiable {
    public let id: UUID
    public let name: String
    public let type: HardwareWalletType
    public let identifier: String  // Bluetooth UUID, USB ID, etc.

    public init(
        id: UUID = UUID(),
        name: String,
        type: HardwareWalletType,
        identifier: String
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.identifier = identifier
    }
}

// MARK: - Hardware Wallet Errors

public enum HardwareWalletError: LocalizedError {
    case notConnected
    case connectionFailed(String)
    case deviceLocked
    case userCancelled
    case invalidDerivationPath
    case unsupportedOperation
    case communicationError(String)
    case invalidResponse
    case deviceNotFound
    case bluetoothUnavailable
    case nfcUnavailable
    case timeout

    public var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Hardware wallet is not connected"
        case .connectionFailed(let reason):
            return "Failed to connect: \(reason)"
        case .deviceLocked:
            return "Device is locked. Please unlock it"
        case .userCancelled:
            return "Operation cancelled by user"
        case .invalidDerivationPath:
            return "Invalid derivation path"
        case .unsupportedOperation:
            return "Operation not supported by this device"
        case .communicationError(let error):
            return "Communication error: \(error)"
        case .invalidResponse:
            return "Invalid response from device"
        case .deviceNotFound:
            return "Device not found"
        case .bluetoothUnavailable:
            return "Bluetooth is not available"
        case .nfcUnavailable:
            return "NFC is not available"
        case .timeout:
            return "Operation timed out"
        }
    }
}

// MARK: - QR Code Protocol

public protocol QRCodeHardwareWalletProtocol: HardwareWalletProtocol {
    func generateQRCode(for psbt: PSBT) async throws -> [QRCodeFrame]
    func parseQRCode(_ frames: [QRCodeFrame]) async throws -> PSBT
}

public struct QRCodeFrame {
    public let index: Int
    public let total: Int
    public let data: Data

    public init(index: Int, total: Int, data: Data) {
        self.index = index
        self.total = total
        self.data = data
    }
}

// MARK: - Bluetooth Protocol

public protocol BluetoothHardwareWalletProtocol: HardwareWalletProtocol {
    var peripheral: CBPeripheral? { get }
    func startScanning() async throws
    func stopScanning()
    func pair() async throws
}

// MARK: - NFC Protocol

public protocol NFCHardwareWalletProtocol: HardwareWalletProtocol {
    func startNFCSession() async throws
    func sendAPDU(_ command: Data) async throws -> Data
}

// MARK: - Hardware Wallet Communication

public class HardwareWalletCommunicator {
    public enum Command {
        case getPublicKey(derivationPath: String)
        case signTransaction(psbt: PSBT)
        case signMessage(message: String)
        case displayAddress(address: String, path: String)
        case getDeviceInfo
        case unlock(pin: String?)
    }

    public enum Response {
        case publicKey(PublicKey)
        case signedTransaction(PSBT)
        case signature(Data)
        case addressVerified(Bool)
        case deviceInfo(HardwareDeviceInfo)
        case success
        case error(HardwareWalletError)
    }
}