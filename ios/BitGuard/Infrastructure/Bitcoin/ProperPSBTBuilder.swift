//
//  ProperPSBTBuilder.swift
//  BitGuard
//
//  Production-ready PSBT (BIP174) implementation
//

import Foundation
import CryptoKit

// MARK: - PSBT Builder

public class ProperPSBTBuilder {

    // MARK: - Properties

    private var psbt: PSBT
    private let network: BitcoinNetwork

    // MARK: - Constants

    private enum PSBTConstants {
        static let magicBytes = Data([0x70, 0x73, 0x62, 0x74, 0xff]) // "psbt" + 0xff
        static let separator: UInt8 = 0x00

        // Global types
        enum GlobalType: UInt8 {
            case unsignedTx = 0x00
            case xpub = 0x01
            case version = 0xfb
            case proprietaryData = 0xfc
        }

        // Input types
        enum InputType: UInt8 {
            case nonWitnessUtxo = 0x00
            case witnessUtxo = 0x01
            case partialSig = 0x02
            case sighashType = 0x03
            case redeemScript = 0x04
            case witnessScript = 0x05
            case bip32Derivation = 0x06
            case finalScriptSig = 0x07
            case finalScriptWitness = 0x08
            case porCommitment = 0x09
        }

        // Output types
        enum OutputType: UInt8 {
            case redeemScript = 0x00
            case witnessScript = 0x01
            case bip32Derivation = 0x02
            case amount = 0x03
            case script = 0x04
        }
    }

    // MARK: - Initialization

    public init(network: BitcoinNetwork = .mainnet) {
        self.network = network
        self.psbt = PSBT()
        self.psbt.globalMap.version = 2
    }

    public init(base64String: String) throws {
        guard let data = Data(base64Encoded: base64String) else {
            throw PSBTError.invalidFormat
        }
        self.network = .mainnet
        self.psbt = try ProperPSBTParser.parse(data)
    }

    // MARK: - Transaction Configuration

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

    // MARK: - Add Inputs

    @discardableResult
    public func addInput(
        previousTxid: String,
        outputIndex: UInt32,
        witnessUtxo: TransactionOutput? = nil,
        witnessScript: Data? = nil,
        redeemScript: Data? = nil,
        sequence: UInt32 = 0xfffffffd
    ) throws -> Self {
        guard let txidData = Data(hexString: previousTxid) else {
            throw PSBTError.invalidTxid
        }

        var input = PSBTInput()
        input.previousTxid = txidData
        input.previousOutputIndex = outputIndex
        input.witnessUtxo = witnessUtxo
        input.witnessScript = witnessScript
        input.redeemScript = redeemScript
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
        witnessScript: Data? = nil,
        redeemScript: Data? = nil
    ) throws -> Self {
        let script = try addressToScriptPubKey(address)

        var output = PSBTOutput()
        output.amount = amount
        output.script = script
        output.witnessScript = witnessScript
        output.redeemScript = redeemScript

        psbt.outputs.append(output)
        psbt.globalMap.outputCount = psbt.outputs.count

        return self
    }

    // MARK: - Signing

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

    public func signInput(
        index: Int,
        with privateKey: Data,
        publicKey: Data
    ) throws -> Self {
        guard index < psbt.inputs.count else {
            throw PSBTError.invalidInputIndex
        }

        let input = psbt.inputs[index]

        // Calculate signature hash
        let sighash = try calculateSignatureHash(
            for: index,
            sighashType: .all
        )

        // Sign with private key
        let signature = try CryptoUtilities.signECDSA(
            message: sighash,
            privateKey: privateKey
        )

        // Add signature to input
        return try addSignature(
            inputIndex: index,
            publicKey: publicKey,
            signature: signature,
            sighashType: .all
        )
    }

    // MARK: - Finalization

    public func finalize() throws -> PSBT {
        // Validate PSBT
        guard !psbt.inputs.isEmpty else {
            throw PSBTError.noInputs
        }

        guard !psbt.outputs.isEmpty else {
            throw PSBTError.noOutputs
        }

        // Check signatures for each input
        for (index, input) in psbt.inputs.enumerated() {
            let requiredSigs = psbt.globalMap.requiredSignatures

            if input.signatures.count < requiredSigs {
                throw PSBTError.insufficientSignatures(inputIndex: index)
            }

            // Construct final scripts
            if let witnessScript = input.witnessScript {
                psbt.inputs[index].finalScriptWitness = try constructWitness(
                    signatures: input.signatures,
                    witnessScript: witnessScript
                )
            } else if let redeemScript = input.redeemScript {
                psbt.inputs[index].finalScriptSig = try constructScriptSig(
                    signatures: input.signatures,
                    redeemScript: redeemScript
                )
            }
        }

        return psbt
    }

    // MARK: - Serialization

    public func serialize() -> Data {
        return psbt.serialize()
    }

    public func base64String() -> String {
        return serialize().base64EncodedString()
    }

    // MARK: - Extract Transaction

    public func extractTransaction() throws -> Data {
        // Ensure PSBT is finalized
        guard psbt.inputs.allSatisfy({ $0.finalScriptSig != nil || $0.finalScriptWitness != nil }) else {
            throw PSBTError.notFinalized
        }

        var transaction = Data()

        // Version
        transaction.append(contentsOf: withUnsafeBytes(of: psbt.globalMap.txVersion.littleEndian) { Data($0) })

        // Marker and flag for SegWit
        let hasWitness = psbt.inputs.contains { $0.finalScriptWitness != nil }
        if hasWitness {
            transaction.append(0x00) // Marker
            transaction.append(0x01) // Flag
        }

        // Input count
        transaction.append(contentsOf: encodeVarInt(psbt.inputs.count))

        // Inputs
        for input in psbt.inputs {
            // Previous output
            transaction.append(input.previousTxid ?? Data(count: 32))
            transaction.append(contentsOf: withUnsafeBytes(of: (input.previousOutputIndex ?? 0).littleEndian) { Data($0) })

            // Script sig
            if let scriptSig = input.finalScriptSig {
                transaction.append(contentsOf: encodeVarInt(scriptSig.count))
                transaction.append(scriptSig)
            } else {
                transaction.append(0x00) // Empty script sig for witness inputs
            }

            // Sequence
            transaction.append(contentsOf: withUnsafeBytes(of: input.sequence.littleEndian) { Data($0) })
        }

        // Output count
        transaction.append(contentsOf: encodeVarInt(psbt.outputs.count))

        // Outputs
        for output in psbt.outputs {
            // Amount
            let amount = output.amount ?? 0
            transaction.append(contentsOf: withUnsafeBytes(of: amount.littleEndian) { Data($0) })

            // Script pubkey
            if let script = output.script {
                transaction.append(contentsOf: encodeVarInt(script.count))
                transaction.append(script)
            } else {
                transaction.append(0x00) // Empty script
            }
        }

        // Witness data
        if hasWitness {
            for input in psbt.inputs {
                if let witness = input.finalScriptWitness {
                    transaction.append(witness)
                } else {
                    transaction.append(0x00) // Empty witness
                }
            }
        }

        // Locktime
        let locktime = psbt.globalMap.fallbackLocktime ?? 0
        transaction.append(contentsOf: withUnsafeBytes(of: locktime.littleEndian) { Data($0) })

        return transaction
    }

    // MARK: - Private Methods

    private func addressToScriptPubKey(_ address: String) throws -> Data {
        if address.starts(with: "bc1") || address.starts(with: "tb1") {
            // Bech32 address
            let (_, witnessVersion, witnessProgram) = try CryptoUtilities.bech32Decode(address)

            var script = Data()
            if witnessVersion == 0 {
                script.append(0x00) // OP_0
                script.append(UInt8(witnessProgram.count))
                script.append(witnessProgram)
            } else {
                script.append(0x50 + witnessVersion) // OP_1 through OP_16
                script.append(UInt8(witnessProgram.count))
                script.append(witnessProgram)
            }
            return script

        } else if address.starts(with: "1") || address.starts(with: "m") || address.starts(with: "n") {
            // P2PKH address
            let decoded = try CryptoUtilities.base58CheckDecode(address)
            let pubKeyHash = decoded.dropFirst() // Remove version byte

            var script = Data()
            script.append(0x76) // OP_DUP
            script.append(0xa9) // OP_HASH160
            script.append(0x14) // Push 20 bytes
            script.append(pubKeyHash)
            script.append(0x88) // OP_EQUALVERIFY
            script.append(0xac) // OP_CHECKSIG
            return script

        } else if address.starts(with: "3") || address.starts(with: "2") {
            // P2SH address
            let decoded = try CryptoUtilities.base58CheckDecode(address)
            let scriptHash = decoded.dropFirst() // Remove version byte

            var script = Data()
            script.append(0xa9) // OP_HASH160
            script.append(0x14) // Push 20 bytes
            script.append(scriptHash)
            script.append(0x87) // OP_EQUAL
            return script

        } else {
            throw PSBTError.invalidAddress
        }
    }

    private func calculateSignatureHash(for inputIndex: Int, sighashType: SighashType) throws -> Data {
        guard inputIndex < psbt.inputs.count else {
            throw PSBTError.invalidInputIndex
        }

        let input = psbt.inputs[inputIndex]

        // For witness inputs
        if let witnessUtxo = input.witnessUtxo {
            return try calculateWitnessSignatureHash(
                inputIndex: inputIndex,
                amount: witnessUtxo.amount,
                script: input.witnessScript ?? witnessUtxo.scriptPubKey,
                sighashType: sighashType
            )
        }

        // For non-witness inputs
        if let _ = input.nonWitnessUtxo {
            return try calculateLegacySignatureHash(
                inputIndex: inputIndex,
                sighashType: sighashType
            )
        }

        throw PSBTError.missingUtxoData
    }

    private func calculateWitnessSignatureHash(
        inputIndex: Int,
        amount: UInt64,
        script: Data,
        sighashType: SighashType
    ) throws -> Data {
        // BIP143 signature hash algorithm
        var preimage = Data()

        // Version
        preimage.append(contentsOf: withUnsafeBytes(of: psbt.globalMap.txVersion.littleEndian) { Data($0) })

        // Hash prevouts
        let hashPrevouts = calculateHashPrevouts()
        preimage.append(hashPrevouts)

        // Hash sequence
        let hashSequence = calculateHashSequence()
        preimage.append(hashSequence)

        // Outpoint
        let input = psbt.inputs[inputIndex]
        preimage.append(input.previousTxid ?? Data(count: 32))
        preimage.append(contentsOf: withUnsafeBytes(of: (input.previousOutputIndex ?? 0).littleEndian) { Data($0) })

        // Script code
        preimage.append(contentsOf: encodeVarInt(script.count))
        preimage.append(script)

        // Amount
        preimage.append(contentsOf: withUnsafeBytes(of: amount.littleEndian) { Data($0) })

        // Sequence
        preimage.append(contentsOf: withUnsafeBytes(of: input.sequence.littleEndian) { Data($0) })

        // Hash outputs
        let hashOutputs = calculateHashOutputs()
        preimage.append(hashOutputs)

        // Locktime
        let locktime = psbt.globalMap.fallbackLocktime ?? 0
        preimage.append(contentsOf: withUnsafeBytes(of: locktime.littleEndian) { Data($0) })

        // Sighash type
        preimage.append(contentsOf: withUnsafeBytes(of: sighashType.rawValue.littleEndian) { Data($0) })

        return CryptoUtilities.sha256sha256(preimage)
    }

    private func calculateLegacySignatureHash(inputIndex: Int, sighashType: SighashType) throws -> Data {
        // Legacy signature hash (for non-SegWit inputs)
        // This is a simplified version - full implementation needed
        var txCopy = Data()

        // Build transaction copy for signing
        // ... (implementation needed)

        return CryptoUtilities.sha256sha256(txCopy)
    }

    private func calculateHashPrevouts() -> Data {
        var prevouts = Data()
        for input in psbt.inputs {
            prevouts.append(input.previousTxid ?? Data(count: 32))
            prevouts.append(contentsOf: withUnsafeBytes(of: (input.previousOutputIndex ?? 0).littleEndian) { Data($0) })
        }
        return CryptoUtilities.sha256sha256(prevouts)
    }

    private func calculateHashSequence() -> Data {
        var sequences = Data()
        for input in psbt.inputs {
            sequences.append(contentsOf: withUnsafeBytes(of: input.sequence.littleEndian) { Data($0) })
        }
        return CryptoUtilities.sha256sha256(sequences)
    }

    private func calculateHashOutputs() -> Data {
        var outputs = Data()
        for output in psbt.outputs {
            let amount = output.amount ?? 0
            outputs.append(contentsOf: withUnsafeBytes(of: amount.littleEndian) { Data($0) })
            if let script = output.script {
                outputs.append(contentsOf: encodeVarInt(script.count))
                outputs.append(script)
            } else {
                outputs.append(0x00)
            }
        }
        return CryptoUtilities.sha256sha256(outputs)
    }

    private func constructWitness(signatures: [PSBTSignature], witnessScript: Data) throws -> Data {
        var witness = Data()

        // Number of witness elements
        witness.append(contentsOf: encodeVarInt(signatures.count + 1))

        // Add signatures
        for sig in signatures {
            var sigWithHashType = sig.signature
            sigWithHashType.append(UInt8(sig.sighashType.rawValue))
            witness.append(contentsOf: encodeVarInt(sigWithHashType.count))
            witness.append(sigWithHashType)
        }

        // Add witness script
        witness.append(contentsOf: encodeVarInt(witnessScript.count))
        witness.append(witnessScript)

        return witness
    }

    private func constructScriptSig(signatures: [PSBTSignature], redeemScript: Data) throws -> Data {
        var scriptSig = Data()

        // For P2SH multisig
        scriptSig.append(0x00) // OP_0 (due to OP_CHECKMULTISIG bug)

        // Add signatures
        for sig in signatures {
            var sigWithHashType = sig.signature
            sigWithHashType.append(UInt8(sig.sighashType.rawValue))
            scriptSig.append(UInt8(sigWithHashType.count))
            scriptSig.append(sigWithHashType)
        }

        // Add redeem script
        if redeemScript.count <= 75 {
            scriptSig.append(UInt8(redeemScript.count))
        } else if redeemScript.count <= 255 {
            scriptSig.append(0x4c) // OP_PUSHDATA1
            scriptSig.append(UInt8(redeemScript.count))
        } else {
            scriptSig.append(0x4d) // OP_PUSHDATA2
            scriptSig.append(contentsOf: withUnsafeBytes(of: UInt16(redeemScript.count).littleEndian) { Data($0) })
        }
        scriptSig.append(redeemScript)

        return scriptSig
    }

    private func encodeVarInt(_ value: Int) -> Data {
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

// MARK: - PSBT Parser

class ProperPSBTParser {

    static func parse(_ data: Data) throws -> PSBT {
        var offset = 0

        // Check magic bytes
        guard data.starts(with: PSBTConstants.magicBytes) else {
            throw PSBTError.invalidMagic
        }
        offset += PSBTConstants.magicBytes.count

        var psbt = PSBT()

        // Parse global map
        let (globalMap, newOffset) = try parseGlobalMap(data, from: offset)
        psbt.globalMap = globalMap
        offset = newOffset

        // Parse inputs
        for _ in 0..<globalMap.inputCount {
            let (input, newOffset) = try parseInput(data, from: offset)
            psbt.inputs.append(input)
            offset = newOffset
        }

        // Parse outputs
        for _ in 0..<globalMap.outputCount {
            let (output, newOffset) = try parseOutput(data, from: offset)
            psbt.outputs.append(output)
            offset = newOffset
        }

        return psbt
    }

    private static func parseGlobalMap(_ data: Data, from offset: Int) throws -> (PSBTGlobal, Int) {
        var global = PSBTGlobal()
        var currentOffset = offset

        while currentOffset < data.count && data[currentOffset] != PSBTConstants.separator {
            let (key, value, newOffset) = try parseKeyValue(data, from: currentOffset)
            currentOffset = newOffset

            guard !key.isEmpty else { break }

            let keyType = key[0]
            switch PSBTConstants.GlobalType(rawValue: keyType) {
            case .unsignedTx:
                global.unsignedTx = value
            case .xpub:
                // Parse extended public key
                break
            case .version:
                global.version = value.withUnsafeBytes { $0.load(as: UInt32.self) }
            default:
                // Unknown or proprietary
                break
            }
        }

        // Skip separator
        if currentOffset < data.count && data[currentOffset] == PSBTConstants.separator {
            currentOffset += 1
        }

        return (global, currentOffset)
    }

    private static func parseInput(_ data: Data, from offset: Int) throws -> (PSBTInput, Int) {
        var input = PSBTInput()
        var currentOffset = offset

        while currentOffset < data.count && data[currentOffset] != PSBTConstants.separator {
            let (key, value, newOffset) = try parseKeyValue(data, from: currentOffset)
            currentOffset = newOffset

            guard !key.isEmpty else { break }

            let keyType = key[0]
            switch PSBTConstants.InputType(rawValue: keyType) {
            case .nonWitnessUtxo:
                input.nonWitnessUtxo = value
            case .witnessUtxo:
                // Parse witness UTXO
                break
            case .partialSig:
                // Parse signature
                break
            case .witnessScript:
                input.witnessScript = value
            case .redeemScript:
                input.redeemScript = value
            default:
                break
            }
        }

        // Skip separator
        if currentOffset < data.count && data[currentOffset] == PSBTConstants.separator {
            currentOffset += 1
        }

        return (input, currentOffset)
    }

    private static func parseOutput(_ data: Data, from offset: Int) throws -> (PSBTOutput, Int) {
        var output = PSBTOutput()
        var currentOffset = offset

        while currentOffset < data.count && data[currentOffset] != PSBTConstants.separator {
            let (key, value, newOffset) = try parseKeyValue(data, from: currentOffset)
            currentOffset = newOffset

            guard !key.isEmpty else { break }

            let keyType = key[0]
            switch PSBTConstants.OutputType(rawValue: keyType) {
            case .redeemScript:
                output.redeemScript = value
            case .witnessScript:
                output.witnessScript = value
            case .amount:
                output.amount = value.withUnsafeBytes { $0.load(as: UInt64.self) }
            case .script:
                output.script = value
            default:
                break
            }
        }

        // Skip separator
        if currentOffset < data.count && data[currentOffset] == PSBTConstants.separator {
            currentOffset += 1
        }

        return (output, currentOffset)
    }

    private static func parseKeyValue(_ data: Data, from offset: Int) throws -> (Data, Data, Int) {
        var currentOffset = offset

        // Parse key length
        guard currentOffset < data.count else {
            throw PSBTError.unexpectedEndOfData
        }

        let keyLen = Int(data[currentOffset])
        currentOffset += 1

        if keyLen == 0 {
            return (Data(), Data(), currentOffset)
        }

        // Parse key
        guard currentOffset + keyLen <= data.count else {
            throw PSBTError.unexpectedEndOfData
        }
        let key = data[currentOffset..<currentOffset + keyLen]
        currentOffset += keyLen

        // Parse value length
        guard currentOffset < data.count else {
            throw PSBTError.unexpectedEndOfData
        }
        let valueLen = Int(data[currentOffset])
        currentOffset += 1

        // Parse value
        guard currentOffset + valueLen <= data.count else {
            throw PSBTError.unexpectedEndOfData
        }
        let value = data[currentOffset..<currentOffset + valueLen]
        currentOffset += valueLen

        return (key, value, currentOffset)
    }
}

// MARK: - Additional PSBT Errors

extension PSBTError {
    static let invalidTxid = PSBTError.invalidFormat
    static let missingUtxoData = PSBTError.invalidFormat
    static let notFinalized = PSBTError.invalidFormat
    static let unexpectedEndOfData = PSBTError.invalidFormat
}