//
//  PSBTBuilder.swift
//  BitGuard
//
//  Partially Signed Bitcoin Transaction (BIP-174) builder and parser.
//

import Foundation
import CryptoKit

// MARK: - PSBT Structure

public struct PSBT: Codable {
    public var globalMap: PSBTGlobal
    public var inputs: [PSBTInput]
    public var outputs: [PSBTOutput]
    public var signatures: [PSBTSignature]

    public init(
        globalMap: PSBTGlobal = PSBTGlobal(),
        inputs: [PSBTInput] = [],
        outputs: [PSBTOutput] = [],
        signatures: [PSBTSignature] = []
    ) {
        self.globalMap = globalMap
        self.inputs = inputs
        self.outputs = outputs
        self.signatures = signatures
    }

    public var isComplete: Bool {
        return inputs.allSatisfy { input in
            input.signatures.count >= globalMap.requiredSignatures
        }
    }

    public var base64String: String {
        return serialize().base64EncodedString()
    }
}

// MARK: - PSBT Global Map

public struct PSBTGlobal: Codable {
    public var version: UInt32 = 2
    public var unsignedTx: Data?
    public var xpubs: [ExtendedPublicKey] = []
    public var txVersion: UInt32 = 2
    public var fallbackLocktime: UInt32?
    public var inputCount: Int = 0
    public var outputCount: Int = 0
    public var txModifiable: TxModifiable?
    public var requiredSignatures: Int = 1
    public var proprietaryData: [String: Data] = [:]
}

public struct TxModifiable: OptionSet, Codable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let inputs = TxModifiable(rawValue: 1 << 0)
    public static let outputs = TxModifiable(rawValue: 1 << 1)
    public static let sighashSingle = TxModifiable(rawValue: 1 << 2)
}

// MARK: - PSBT Input

public struct PSBTInput: Codable {
    public var nonWitnessUtxo: Data?
    public var witnessUtxo: TransactionOutput?
    public var signatures: [PSBTSignature] = []
    public var sighashType: SighashType?
    public var redeemScript: Data?
    public var witnessScript: Data?
    public var bip32Derivations: [BIP32Derivation] = []
    public var finalScriptSig: Data?
    public var finalScriptWitness: Data?
    public var porCommitment: Data?
    public var ripemd160Preimages: [Data: Data] = [:]
    public var sha256Preimages: [Data: Data] = [:]
    public var hash160Preimages: [Data: Data] = [:]
    public var hash256Preimages: [Data: Data] = [:]
    public var previousTxid: Data?
    public var previousOutputIndex: UInt32?
    public var sequence: UInt32 = 0xfffffffd  // RBF enabled by default
    public var requiredTimeLocktime: UInt32?
    public var requiredHeightLocktime: UInt32?
    public var tapKeySig: Data?
    public var tapScriptSigs: [Data: Data] = [:]
    public var tapLeafScripts: [TapLeafScript] = []
    public var tapBip32Derivations: [Data: TapBIP32Derivation] = [:]
    public var tapInternalKey: Data?
    public var tapMerkleRoot: Data?
    public var proprietaryData: [String: Data] = [:]
}

// MARK: - PSBT Output

public struct PSBTOutput: Codable {
    public var redeemScript: Data?
    public var witnessScript: Data?
    public var bip32Derivations: [BIP32Derivation] = []
    public var amount: UInt64?
    public var script: Data?
    public var tapInternalKey: Data?
    public var tapTree: Data?
    public var tapBip32Derivations: [Data: TapBIP32Derivation] = [:]
    public var proprietaryData: [String: Data] = [:]
}

// MARK: - Supporting Types

public struct PSBTSignature: Codable {
    public let publicKey: Data
    public let signature: Data
    public let sighashType: SighashType
}

public enum SighashType: UInt32, Codable {
    case all = 0x01
    case none = 0x02
    case single = 0x03
    case allAnyoneCanPay = 0x81
    case noneAnyoneCanPay = 0x82
    case singleAnyoneCanPay = 0x83
}

public struct ExtendedPublicKey: Codable {
    public let key: String
    public let masterFingerprint: Data
    public let derivationPath: [UInt32]
}

public struct BIP32Derivation: Codable {
    public let publicKey: Data
    public let masterFingerprint: Data
    public let path: [UInt32]
}

public struct TapBIP32Derivation: Codable {
    public let leafHashes: [Data]
    public let masterFingerprint: Data
    public let path: [UInt32]
}

public struct TapLeafScript: Codable {
    public let script: Data
    public let leafVersion: UInt8
    public let controlBlock: Data
}

public struct TransactionOutput: Codable {
    public let amount: UInt64
    public let scriptPubKey: Data
}

// MARK: - PSBT Builder

public class PSBTBuilder {
    private var psbt: PSBT

    public init() {
        self.psbt = PSBT()
    }

    public init(base64String: String) throws {
        guard let data = Data(base64Encoded: base64String) else {
            throw PSBTError.invalidFormat
        }
        self.psbt = try PSBTParser.parse(data)
    }

    // MARK: - Global Configuration

    @discardableResult
    public func setTransaction(version: UInt32 = 2, locktime: UInt32 = 0) -> Self {
        psbt.globalMap.txVersion = version
        psbt.globalMap.fallbackLocktime = locktime
        return self
    }

    @discardableResult
    public func addXpub(_ xpub: ExtendedPublicKey) -> Self {
        psbt.globalMap.xpubs.append(xpub)
        return self
    }

    @discardableResult
    public func setRequiredSignatures(_ count: Int) -> Self {
        psbt.globalMap.requiredSignatures = count
        return self
    }

    // MARK: - Add Inputs

    @discardableResult
    public func addInput(
        previousTx: Data,
        outputIndex: UInt32,
        witnessUtxo: TransactionOutput? = nil,
        witnessScript: Data? = nil,
        sequence: UInt32 = 0xfffffffd
    ) -> Self {
        var input = PSBTInput()
        input.previousTxid = previousTx
        input.previousOutputIndex = outputIndex
        input.witnessUtxo = witnessUtxo
        input.witnessScript = witnessScript
        input.sequence = sequence

        psbt.inputs.append(input)
        psbt.globalMap.inputCount = psbt.inputs.count
        return self
    }

    // MARK: - Add Outputs

    @discardableResult
    public func addOutput(
        amount: UInt64,
        address: String,
        witnessScript: Data? = nil
    ) throws -> Self {
        let script = try addressToScriptPubKey(address)

        var output = PSBTOutput()
        output.amount = amount
        output.script = script
        output.witnessScript = witnessScript

        psbt.outputs.append(output)
        psbt.globalMap.outputCount = psbt.outputs.count
        return self
    }

    // MARK: - Add Signatures

    @discardableResult
    public func addSignature(
        inputIndex: Int,
        publicKey: Data,
        signature: Data,
        sighashType: SighashType = .all
    ) throws -> Self {
        guard inputIndex < psbt.inputs.count else {
            throw PSBTError.invalidInputIndex
        }

        let sig = PSBTSignature(
            publicKey: publicKey,
            signature: signature,
            sighashType: sighashType
        )

        psbt.inputs[inputIndex].signatures.append(sig)
        return self
    }

    // MARK: - Finalize

    public func finalize() throws -> PSBT {
        // Validate PSBT
        guard !psbt.inputs.isEmpty else {
            throw PSBTError.noInputs
        }

        guard !psbt.outputs.isEmpty else {
            throw PSBTError.noOutputs
        }

        // Check if we have enough signatures
        for (index, input) in psbt.inputs.enumerated() {
            if input.signatures.count < psbt.globalMap.requiredSignatures {
                throw PSBTError.insufficientSignatures(inputIndex: index)
            }
        }

        // Construct final witness data for each input
        for i in 0..<psbt.inputs.count {
            if let witnessScript = psbt.inputs[i].witnessScript {
                psbt.inputs[i].finalScriptWitness = constructWitness(
                    signatures: psbt.inputs[i].signatures,
                    witnessScript: witnessScript
                )
            }
        }

        return psbt
    }

    // MARK: - Build

    public func build() -> PSBT {
        return psbt
    }

    // MARK: - Private Methods

    private func addressToScriptPubKey(_ address: String) throws -> Data {
        // Simplified - in production use proper address decoding
        if address.starts(with: "bc1") {
            // Bech32 address
            return try decodeBech32Address(address)
        } else if address.starts(with: "3") {
            // P2SH address
            return try decodeP2SHAddress(address)
        } else if address.starts(with: "1") {
            // Legacy P2PKH address
            return try decodeP2PKHAddress(address)
        } else {
            throw PSBTError.invalidAddress
        }
    }

    private func decodeBech32Address(_ address: String) throws -> Data {
        // Simplified Bech32 decoding
        // In production, use proper Bech32 library
        return Data()  // Placeholder
    }

    private func decodeP2SHAddress(_ address: String) throws -> Data {
        // Simplified P2SH decoding
        return Data()  // Placeholder
    }

    private func decodeP2PKHAddress(_ address: String) throws -> Data {
        // Simplified P2PKH decoding
        return Data()  // Placeholder
    }

    private func constructWitness(signatures: [PSBTSignature], witnessScript: Data) -> Data {
        var witness = Data()

        // Add number of witness items
        witness.append(UInt8(signatures.count + 1))

        // Add signatures
        for sig in signatures {
            witness.append(UInt8(sig.signature.count))
            witness.append(sig.signature)
        }

        // Add witness script
        witness.append(UInt8(witnessScript.count))
        witness.append(witnessScript)

        return witness
    }
}

// MARK: - PSBT Parser

public class PSBTParser {
    private static let psbtMagic = Data([0x70, 0x73, 0x62, 0x74, 0xff])  // "psbt" + 0xff

    public static func parse(_ data: Data) throws -> PSBT {
        var offset = 0

        // Check magic bytes
        guard data.starts(with: psbtMagic) else {
            throw PSBTError.invalidMagic
        }
        offset += psbtMagic.count

        var psbt = PSBT()

        // Parse global map
        let globalMapEnd = try findSeparator(in: data, startingAt: offset)
        psbt.globalMap = try parseGlobalMap(data[offset..<globalMapEnd])
        offset = globalMapEnd + 1  // Skip separator

        // Parse inputs
        for _ in 0..<psbt.globalMap.inputCount {
            let inputEnd = try findSeparator(in: data, startingAt: offset)
            let input = try parseInput(data[offset..<inputEnd])
            psbt.inputs.append(input)
            offset = inputEnd + 1
        }

        // Parse outputs
        for _ in 0..<psbt.globalMap.outputCount {
            let outputEnd = try findSeparator(in: data, startingAt: offset)
            let output = try parseOutput(data[offset..<outputEnd])
            psbt.outputs.append(output)
            offset = outputEnd + 1
        }

        return psbt
    }

    private static func findSeparator(in data: Data, startingAt offset: Int) throws -> Int {
        guard let separatorIndex = data[offset...].firstIndex(of: 0x00) else {
            throw PSBTError.missingSeparator
        }
        return separatorIndex
    }

    private static func parseGlobalMap(_ data: Data) throws -> PSBTGlobal {
        // Simplified parsing - in production implement full BIP174 parsing
        var global = PSBTGlobal()

        // Parse key-value pairs
        var offset = 0
        while offset < data.count {
            let keyLength = Int(data[offset])
            offset += 1

            if keyLength == 0 { break }  // Separator

            let key = data[offset..<offset + keyLength]
            offset += keyLength

            let valueLength = Int(data[offset])
            offset += 1

            let value = data[offset..<offset + valueLength]
            offset += valueLength

            // Process based on key type (first byte of key)
            if let keyType = key.first {
                switch keyType {
                case 0x00:  // Unsigned transaction
                    global.unsignedTx = value
                case 0x01:  // Extended public key
                    // Parse xpub
                    break
                default:
                    // Unknown key type
                    break
                }
            }
        }

        return global
    }

    private static func parseInput(_ data: Data) throws -> PSBTInput {
        // Simplified parsing
        return PSBTInput()
    }

    private static func parseOutput(_ data: Data) throws -> PSBTOutput {
        // Simplified parsing
        return PSBTOutput()
    }
}

// MARK: - PSBT Serialization

extension PSBT {
    public func serialize() -> Data {
        var data = Data()

        // Add magic bytes
        data.append(contentsOf: [0x70, 0x73, 0x62, 0x74, 0xff])

        // Serialize global map
        data.append(globalMap.serialize())
        data.append(0x00)  // Separator

        // Serialize inputs
        for input in inputs {
            data.append(input.serialize())
            data.append(0x00)  // Separator
        }

        // Serialize outputs
        for output in outputs {
            data.append(output.serialize())
            data.append(0x00)  // Separator
        }

        return data
    }
}

extension PSBTGlobal {
    func serialize() -> Data {
        var data = Data()

        // Add version
        data.append(keyValue(key: Data([0x00]), value: withUnsafeBytes(of: version.littleEndian) { Data($0) }))

        // Add other fields...

        return data
    }
}

extension PSBTInput {
    func serialize() -> Data {
        var data = Data()

        // Serialize input fields
        if let witnessUtxo = witnessUtxo {
            // Add witness UTXO
            var utxoData = Data()
            utxoData.append(contentsOf: withUnsafeBytes(of: witnessUtxo.amount.littleEndian) { Data($0) })
            utxoData.append(witnessUtxo.scriptPubKey)
            data.append(keyValue(key: Data([0x01]), value: utxoData))
        }

        // Add other fields...

        return data
    }
}

extension PSBTOutput {
    func serialize() -> Data {
        var data = Data()

        // Serialize output fields
        if let amount = amount {
            data.append(keyValue(key: Data([0x03]), value: withUnsafeBytes(of: amount.littleEndian) { Data($0) }))
        }

        // Add other fields...

        return data
    }
}

// MARK: - Helper Functions

private func keyValue(key: Data, value: Data) -> Data {
    var data = Data()
    data.append(UInt8(key.count))
    data.append(key)
    data.append(UInt8(value.count))
    data.append(value)
    return data
}

// MARK: - PSBT Errors

public enum PSBTError: LocalizedError {
    case invalidFormat
    case invalidMagic
    case missingSeparator
    case invalidInputIndex
    case noInputs
    case noOutputs
    case insufficientSignatures(inputIndex: Int)
    case invalidAddress
    case serializationFailed

    public var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "Invalid PSBT format"
        case .invalidMagic:
            return "Invalid PSBT magic bytes"
        case .missingSeparator:
            return "Missing separator in PSBT"
        case .invalidInputIndex:
            return "Invalid input index"
        case .noInputs:
            return "PSBT has no inputs"
        case .noOutputs:
            return "PSBT has no outputs"
        case .insufficientSignatures(let index):
            return "Insufficient signatures for input \(index)"
        case .invalidAddress:
            return "Invalid Bitcoin address"
        case .serializationFailed:
            return "Failed to serialize PSBT"
        }
    }
}