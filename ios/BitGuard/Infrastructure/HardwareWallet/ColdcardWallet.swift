//
//  ColdcardWallet.swift
//  BitGuard
//
//  Coldcard hardware wallet implementation using QR codes
//

import Foundation
import AVFoundation
import UIKit
import CoreImage

// MARK: - Coldcard Wallet Implementation

public class ColdcardWallet: HardwareWalletProtocol {

    // MARK: - Properties

    public let name: String
    public let isConnected: Bool = true // Always "connected" for QR-based
    public let supportedNetworks: [BitcoinNetwork] = [.mainnet, .testnet]
    public let supportedScriptTypes: [ScriptType] = [.p2pkh, .p2sh, .p2wpkh, .p2wsh]

    private let device: HardwareDevice
    private let qrCodeGenerator = QRCodeGenerator()
    private let qrCodeScanner = QRCodeScanner()

    // MARK: - Initialization

    public init(device: HardwareDevice) {
        self.device = device
        self.name = device.name
    }

    // MARK: - HardwareWalletProtocol

    public func connect() async throws {
        // No connection needed for QR-based communication
        // Could show instructions to user
    }

    public func disconnect() async throws {
        // No disconnection needed
    }

    public func getPublicKey(path: String) async throws -> PublicKey {
        // Generate QR code request for public key export
        let request = ColdcardRequest.exportPublicKey(path: path)
        let qrCode = try qrCodeGenerator.generate(request: request)

        // Show QR code to user (would need UI integration)
        // For now, throw not implemented
        throw HardwareWalletError.notImplemented("QR code display UI needed")
    }

    public func signTransaction(_ psbt: PSBT, paths: [String]) async throws -> PSBT {
        // For large PSBTs, use animated QR codes (BC-UR format)
        let psbtData = try encodePSBTForColdcard(psbt)

        if psbtData.count > 1000 {
            // Use animated QR codes for large data
            let fragments = try createAnimatedQRFragments(data: psbtData)
            let qrCodes = try fragments.map { fragment in
                try qrCodeGenerator.generateFromData(fragment)
            }

            // Show animated QR codes to user
            // User scans with Coldcard, signs, and shows result QR
            throw HardwareWalletError.notImplemented("Animated QR display UI needed")
        } else {
            // Single QR code for small PSBTs
            let qrCode = try qrCodeGenerator.generateFromData(psbtData)

            // Show QR code and wait for signed response
            throw HardwareWalletError.notImplemented("QR scanning UI needed")
        }
    }

    public func signMessage(_ message: String, path: String) async throws -> String {
        // Generate message signing request
        let request = ColdcardRequest.signMessage(message: message, path: path)
        let qrCode = try qrCodeGenerator.generate(request: request)

        // Show QR code and scan response
        throw HardwareWalletError.notImplemented("QR code UI needed")
    }

    public func getDeviceInfo() async throws -> HardwareDeviceInfo {
        // Coldcard doesn't provide device info via QR
        // Return generic info
        return HardwareDeviceInfo(
            model: "Coldcard",
            firmwareVersion: "Unknown",
            serialNumber: "QR-Based",
            isInitialized: true,
            isLocked: false,
            features: [.bitcoin, .segwit, .taproot, .multisig, .passphrases]
        )
    }

    public func checkFirmwareVersion() async throws -> FirmwareStatus {
        // Cannot check firmware version via QR
        return .upToDate
    }

    // MARK: - Coldcard Specific Methods

    public func importMultisigWallet(config: MultisigConfiguration) async throws -> Data {
        // Generate Coldcard multisig wallet file
        let walletFile = try generateColdcardWalletFile(config: config)
        let qrCode = try qrCodeGenerator.generateFromData(walletFile)

        // Show QR for importing into Coldcard
        throw HardwareWalletError.notImplemented("QR display needed")
    }

    public func exportXPub() async throws -> String {
        // Request xpub export via QR
        let request = ColdcardRequest.exportXPub
        let qrCode = try qrCodeGenerator.generate(request: request)

        // Show QR and scan response
        throw HardwareWalletError.notImplemented("QR scanning needed")
    }

    // MARK: - Helper Methods

    private func encodePSBTForColdcard(_ psbt: PSBT) throws -> Data {
        // Encode PSBT in Coldcard-compatible format
        var encoder = PSBTEncoder()

        // Global data
        encoder.writeVarInt(0) // Global type: unsigned tx
        let unsignedTx = try createUnsignedTransaction(from: psbt)
        encoder.writeVarData(unsignedTx)

        // Write inputs
        for input in psbt.inputs {
            if let witnessUtxo = input.witnessUtxo {
                encoder.writeVarInt(1) // Type: witness UTXO
                encoder.writeVarData(witnessUtxo)
            }

            if let redeemScript = input.redeemScript {
                encoder.writeVarInt(4) // Type: redeem script
                encoder.writeVarData(redeemScript)
            }

            if let witnessScript = input.witnessScript {
                encoder.writeVarInt(5) // Type: witness script
                encoder.writeVarData(witnessScript)
            }

            encoder.writeVarInt(0) // Separator
        }

        // Write outputs
        for output in psbt.outputs {
            if let redeemScript = output.redeemScript {
                encoder.writeVarInt(0) // Type: redeem script
                encoder.writeVarData(redeemScript)
            }

            if let witnessScript = output.witnessScript {
                encoder.writeVarInt(1) // Type: witness script
                encoder.writeVarData(witnessScript)
            }

            encoder.writeVarInt(0) // Separator
        }

        return encoder.data
    }

    private func createUnsignedTransaction(from psbt: PSBT) throws -> Data {
        var tx = Data()

        // Version
        tx.append(contentsOf: withUnsafeBytes(of: UInt32(2).littleEndian) { Data($0) })

        // Marker and flag for SegWit
        if psbt.inputs.contains(where: { $0.isSegwit }) {
            tx.append(contentsOf: [0x00, 0x01])
        }

        // Input count
        tx.append(VarInt(psbt.inputs.count).data)

        // Inputs
        for input in psbt.inputs {
            // Previous output
            tx.append(input.previousTxid ?? Data(repeating: 0, count: 32))
            tx.append(contentsOf: withUnsafeBytes(of: (input.previousOutputIndex ?? 0).littleEndian) { Data($0) })

            // Script sig (empty for unsigned)
            tx.append(0x00)

            // Sequence
            tx.append(contentsOf: withUnsafeBytes(of: UInt32(0xfffffffd).littleEndian) { Data($0) })
        }

        // Output count
        tx.append(VarInt(psbt.outputs.count).data)

        // Outputs
        for output in psbt.outputs {
            // Amount
            tx.append(contentsOf: withUnsafeBytes(of: (output.amount ?? 0).littleEndian) { Data($0) })

            // Script pubkey
            let scriptPubKey = output.scriptPubKey ?? Data()
            tx.append(VarInt(scriptPubKey.count).data)
            tx.append(scriptPubKey)
        }

        // Locktime
        tx.append(contentsOf: withUnsafeBytes(of: UInt32(0).littleEndian) { Data($0) })

        return tx
    }

    private func generateColdcardWalletFile(config: MultisigConfiguration) throws -> Data {
        // Generate Coldcard-compatible multisig wallet file format
        var content = "# Coldcard Multisig Setup\n"
        content += "Name: BitGuard Wallet\n"
        content += "Policy: \(config.requiredSignatures) of \(config.totalCosigners)\n"
        content += "Format: P2WSH\n\n"

        for (index, cosigner) in config.cosigners.enumerated() {
            content += "Key \(index + 1):\n"
            content += "  Name: \(cosigner.name)\n"
            content += "  Master FP: \(cosigner.fingerprint ?? "unknown")\n"
            content += "  Derivation: \(cosigner.publicKey.derivationPath ?? "m/48'/0'/0'/2'")\n"
            content += "  xpub: \(cosigner.publicKey.xpub ?? "")\n\n"
        }

        guard let data = content.data(using: .utf8) else {
            throw HardwareWalletError.invalidResponse
        }

        return data
    }

    private func createAnimatedQRFragments(data: Data, maxSize: Int = 200) throws -> [Data] {
        // Split data into fragments for animated QR codes
        // Using simplified BC-UR format
        var fragments: [Data] = []
        let chunkSize = maxSize - 20 // Leave room for header

        var offset = 0
        var sequenceNumber = 0

        while offset < data.count {
            let remainingBytes = data.count - offset
            let currentChunkSize = min(chunkSize, remainingBytes)

            var fragment = Data()

            // Add BC-UR header
            fragment.append("ur:crypto-psbt/".data(using: .utf8)!)
            fragment.append(contentsOf: withUnsafeBytes(of: UInt16(sequenceNumber).bigEndian) { Data($0) })
            fragment.append(contentsOf: withUnsafeBytes(of: UInt16(data.count / chunkSize).bigEndian) { Data($0) })

            // Add chunk data
            fragment.append(data.subdata(in: offset..<(offset + currentChunkSize)))

            fragments.append(fragment)

            offset += currentChunkSize
            sequenceNumber += 1
        }

        return fragments
    }
}

// MARK: - Coldcard Request Types

enum ColdcardRequest {
    case exportPublicKey(path: String)
    case signMessage(message: String, path: String)
    case exportXPub

    var qrData: Data {
        switch self {
        case .exportPublicKey(let path):
            return "coldcard:export:pubkey:\(path)".data(using: .utf8) ?? Data()
        case .signMessage(let message, let path):
            let payload = "coldcard:sign:message:\(path):\(message)"
            return payload.data(using: .utf8) ?? Data()
        case .exportXPub:
            return "coldcard:export:xpub".data(using: .utf8) ?? Data()
        }
    }
}

// MARK: - QR Code Generator

class QRCodeGenerator {

    func generate(request: ColdcardRequest) throws -> UIImage {
        return try generateFromData(request.qrData)
    }

    func generateFromData(_ data: Data) throws -> UIImage {
        let filter = CIFilter(name: "CIQRCodeGenerator")
        filter?.setValue(data, forKey: "inputMessage")
        filter?.setValue("H", forKey: "inputCorrectionLevel")

        guard let outputImage = filter?.outputImage else {
            throw HardwareWalletError.invalidResponse
        }

        let scaleX = 300.0 / outputImage.extent.size.width
        let scaleY = 300.0 / outputImage.extent.size.height
        let transform = CGAffineTransform(scaleX: scaleX, y: scaleY)
        let scaledImage = outputImage.transformed(by: transform)

        let context = CIContext()
        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            throw HardwareWalletError.invalidResponse
        }

        return UIImage(cgImage: cgImage)
    }
}

// MARK: - QR Code Scanner

class QRCodeScanner: NSObject {

    private var captureSession: AVCaptureSession?
    private var scanCompletion: ((Result<Data, Error>) -> Void)?

    func startScanning(completion: @escaping (Result<Data, Error>) -> Void) {
        self.scanCompletion = completion

        let captureSession = AVCaptureSession()
        self.captureSession = captureSession

        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            completion(.failure(HardwareWalletError.connectionFailed("Camera not available")))
            return
        }

        let videoInput: AVCaptureDeviceInput
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            completion(.failure(error))
            return
        }

        if captureSession.canAddInput(videoInput) {
            captureSession.addInput(videoInput)
        } else {
            completion(.failure(HardwareWalletError.connectionFailed("Could not add video input")))
            return
        }

        let metadataOutput = AVCaptureMetadataOutput()

        if captureSession.canAddOutput(metadataOutput) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        } else {
            completion(.failure(HardwareWalletError.connectionFailed("Could not add metadata output")))
            return
        }

        DispatchQueue.global(qos: .background).async {
            captureSession.startRunning()
        }
    }

    func stopScanning() {
        captureSession?.stopRunning()
        captureSession = nil
        scanCompletion = nil
    }
}

// MARK: - AVCaptureMetadataOutputObjectsDelegate

extension QRCodeScanner: AVCaptureMetadataOutputObjectsDelegate {

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        stopScanning()

        guard let metadataObject = metadataObjects.first,
              let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
              let stringValue = readableObject.stringValue,
              let data = stringValue.data(using: .utf8) else {
            scanCompletion?(.failure(HardwareWalletError.invalidResponse))
            return
        }

        scanCompletion?(.success(data))
    }
}

// MARK: - PSBT Encoder Helper

struct PSBTEncoder {
    var data = Data()

    mutating func writeVarInt(_ value: Int) {
        data.append(VarInt(value).data)
    }

    mutating func writeVarData(_ value: Data) {
        writeVarInt(value.count)
        data.append(value)
    }
}

// MARK: - VarInt Helper

struct VarInt {
    let value: Int

    var data: Data {
        if value < 0xfd {
            return Data([UInt8(value)])
        } else if value <= 0xffff {
            var data = Data([0xfd])
            data.append(contentsOf: withUnsafeBytes(of: UInt16(value).littleEndian) { Data($0) })
            return data
        } else if value <= 0xffffffff {
            var data = Data([0xfe])
            data.append(contentsOf: withUnsafeBytes(of: UInt32(value).littleEndian) { Data($0) })
            return data
        } else {
            var data = Data([0xff])
            data.append(contentsOf: withUnsafeBytes(of: UInt64(value).littleEndian) { Data($0) })
            return data
        }
    }
}