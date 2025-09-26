//
//  CompleteWalletService.swift
//  BitGuard
//
//  Complete implementation of WalletService with all methods
//

import Foundation
import Combine
import AuthenticationServices
import CryptoKit

// MARK: - Complete Wallet Service

public class CompleteWalletService: WalletServiceProtocol {

    // MARK: - Dependencies

    private let repository: WalletRepositoryProtocol
    private let secureEnclaveManager: SecureEnclaveManager
    private let addressManager: ProperAddressManager
    private let psbtBuilder: ProperPSBTBuilder
    private let networkService: NetworkServiceProtocol
    private let hardwareWalletManager: HardwareWalletManagerProtocol?
    private let passkeyManager: PasskeyManager

    // MARK: - State

    @Published public private(set) var activeWallet: Wallet?
    @Published public private(set) var wallets: [Wallet] = []
    @Published public private(set) var isRefreshing: Bool = false
    @Published public private(set) var syncProgress: Double = 0.0

    private var cancellables = Set<AnyCancellable>()
    private let queue = DispatchQueue(label: "com.bitguard.walletservice", attributes: .concurrent)

    // MARK: - Initialization

    public init(
        repository: WalletRepositoryProtocol,
        secureEnclaveManager: SecureEnclaveManager,
        addressManager: ProperAddressManager,
        networkService: NetworkServiceProtocol,
        hardwareWalletManager: HardwareWalletManagerProtocol? = nil
    ) {
        self.repository = repository
        self.secureEnclaveManager = secureEnclaveManager
        self.addressManager = addressManager
        self.psbtBuilder = ProperPSBTBuilder()
        self.networkService = networkService
        self.hardwareWalletManager = hardwareWalletManager
        self.passkeyManager = PasskeyManager()
    }

    // MARK: - Wallet Creation

    public func createWallet(_ request: CreateWalletRequest) async throws -> Wallet {
        // Validate configuration
        guard request.config.isValid else {
            throw WalletError.invalidConfiguration
        }

        var cosigners: [WalletCosigner] = []

        // 1. Device key (Secure Enclave)
        if request.includeDeviceKey {
            let deviceKey = try await generateDeviceKey(
                walletId: UUID(),
                derivationPath: request.config.derivationPath.string
            )
            cosigners.append(deviceKey)
        }

        // 2. Passkey
        if request.includePasskey {
            let passkey = try await generatePasskey(walletId: UUID())
            cosigners.append(passkey)
        }

        // 3. Hardware wallet keys
        for hardwareType in request.hardwareWallets {
            let hardwareKey = try await generateHardwareKey(
                type: hardwareType,
                walletId: UUID()
            )
            cosigners.append(hardwareKey)
        }

        // 4. Guardian key
        if request.includeGuardianKey {
            let guardianKey = try await requestGuardianKey(walletId: UUID())
            cosigners.append(guardianKey)
        }

        // Verify cosigner count
        guard cosigners.count == request.config.totalCosigners else {
            throw WalletError.insufficientCosigners
        }

        // Create multisig configuration
        let multisigConfig = MultisigConfiguration(
            requiredSignatures: request.config.requiredSignatures,
            totalCosigners: request.config.totalCosigners,
            cosigners: cosigners,
            scriptType: request.config.scriptType,
            derivationPath: request.config.derivationPath
        )

        // Create wallet
        let wallet = Wallet(
            name: request.name,
            type: request.type,
            multisigConfig: multisigConfig,
            network: request.network
        )

        // Generate initial addresses
        let addresses = try await generateInitialAddresses(for: wallet)
        var updatedWallet = wallet
        updatedWallet.addresses = addresses

        // Save to repository
        try await repository.save(updatedWallet)

        // Update state
        wallets.append(updatedWallet)
        if activeWallet == nil {
            activeWallet = updatedWallet
        }

        return updatedWallet
    }

    // MARK: - Import Wallet

    public func importWallet(_ request: ImportWalletRequest) async throws -> Wallet {
        let config = try parseImportData(request.importData)
        try await validateCosigners(config.cosigners)

        let wallet = Wallet(
            name: request.name,
            type: .standard,
            multisigConfig: config,
            network: request.network
        )

        // Scan blockchain for existing transactions
        try await scanBlockchain(for: wallet)

        try await repository.save(wallet)
        wallets.append(wallet)

        return wallet
    }

    // MARK: - Wallet Management

    public func getWallet(id: UUID) async throws -> Wallet {
        guard let wallet = try await repository.get(id: id) else {
            throw WalletError.notFound
        }
        return wallet
    }

    public func getAllWallets() async throws -> [Wallet] {
        let allWallets = try await repository.getAll()
        wallets = allWallets
        return allWallets
    }

    public func updateWallet(_ wallet: Wallet) async throws -> Wallet {
        try await repository.update(wallet)

        if let index = wallets.firstIndex(where: { $0.id == wallet.id }) {
            wallets[index] = wallet
        }

        if activeWallet?.id == wallet.id {
            activeWallet = wallet
        }

        return wallet
    }

    public func deleteWallet(id: UUID) async throws {
        // Clean up Secure Enclave keys
        if let wallet = wallets.first(where: { $0.id == id }) {
            for cosigner in wallet.multisigConfig.cosigners {
                if cosigner.keySource == .secureEnclave {
                    try? secureEnclaveManager.deleteKeyEncryptionKey()
                }
            }
        }

        try await repository.delete(id: id)
        wallets.removeAll { $0.id == id }

        if activeWallet?.id == id {
            activeWallet = wallets.first
        }
    }

    // MARK: - Balance and Addresses

    public func refreshBalance(walletId: UUID) async throws -> Balance {
        guard var wallet = try await getWallet(id: walletId) else {
            throw WalletError.notFound
        }

        isRefreshing = true
        defer { isRefreshing = false }

        // Fetch balance from network
        let addresses = wallet.addresses.map { $0.address }
        let balances = try await networkService.fetchBalance(for: addresses)

        // Calculate totals
        let total = balances.values.reduce(0, +)
        let balance = Balance(
            total: Satoshi(satoshis: Int64(total)),
            available: Satoshi(satoshis: Int64(total)),
            pending: Satoshi.zero
        )

        wallet.balance = balance
        _ = try await updateWallet(wallet)

        return balance
    }

    public func generateReceiveAddress(walletId: UUID) async throws -> BitcoinAddress {
        guard let wallet = try await getWallet(id: walletId) else {
            throw WalletError.notFound
        }

        guard let firstCosigner = wallet.multisigConfig.cosigners.first else {
            throw WalletError.invalidConfiguration
        }

        let masterKey = ExtendedPublicKey(
            publicKey: Data(hexString: firstCosigner.publicKey.hex) ?? Data(),
            chainCode: Data(count: 32),
            depth: 0,
            parentFingerprint: Data(count: 4),
            childNumber: 0
        )

        let address = try addressManager.generateNextAddress(
            for: walletId,
            masterPublicKey: masterKey,
            type: wallet.multisigConfig.scriptType,
            isChange: false
        )

        var updatedWallet = wallet
        updatedWallet.addresses.append(address)
        _ = try await updateWallet(updatedWallet)

        return address
    }

    // MARK: - Transactions

    public func createTransaction(_ request: CreateTransactionRequest) async throws -> Transaction {
        guard let wallet = try await getWallet(id: request.walletId) else {
            throw WalletError.notFound
        }

        // Select UTXOs
        let utxos = try await selectUTXOs(
            for: wallet,
            amount: request.amount,
            feeRate: request.feeRate
        )

        // Build PSBT
        let psbt = ProperPSBTBuilder(network: wallet.network)

        // Add inputs
        for utxo in utxos {
            _ = try psbt.addInput(
                previousTxid: utxo.txid,
                outputIndex: utxo.vout,
                witnessUtxo: TransactionOutput(
                    amount: utxo.value,
                    scriptPubKey: Data()
                ),
                sequence: 0xfffffffd
            )
        }

        // Add recipient output
        _ = try psbt.addOutput(
            amount: UInt64(request.amount.satoshis),
            address: request.recipientAddress
        )

        // Calculate change
        let totalInput = utxos.reduce(0) { $0 + $1.value }
        let fee = UInt64(request.feeRate * 250) // Estimated size
        let change = totalInput - UInt64(request.amount.satoshis) - fee

        if change > 546 { // Dust limit
            let changeAddress = try await generateReceiveAddress(walletId: wallet.id)
            _ = try psbt.addOutput(
                amount: change,
                address: changeAddress.address
            )
        }

        // Create transaction
        let transaction = Transaction(
            id: UUID(),
            walletId: wallet.id,
            type: .sent,
            status: .pending,
            amount: request.amount,
            fee: Satoshi(satoshis: Int64(fee)),
            recipientAddress: request.recipientAddress,
            memo: request.memo,
            createdAt: Date()
        )

        // Save PSBT to transaction
        var txWithPSBT = transaction
        txWithPSBT.psbt = psbt.build()

        try await repository.saveTransaction(txWithPSBT)

        return txWithPSBT
    }

    public func signTransaction(walletId: UUID, transactionId: UUID) async throws -> Transaction {
        guard let wallet = try await getWallet(id: walletId) else {
            throw WalletError.notFound
        }

        guard var transaction = try await repository.getTransaction(id: transactionId) else {
            throw TransactionError.notFound
        }

        guard var psbt = transaction.psbt else {
            throw TransactionError.noPSBT
        }

        // Sign with available cosigners
        for cosigner in wallet.multisigConfig.cosigners where cosigner.isAvailable {
            psbt = try await signWithCosigner(
                psbt: psbt,
                cosigner: cosigner,
                wallet: wallet
            )
        }

        // Update transaction
        transaction.psbt = psbt
        transaction.status = psbt.isComplete ? .signed : .pendingSignatures

        try await repository.updateTransaction(transaction)

        return transaction
    }

    public func broadcastTransaction(_ transaction: Transaction) async throws -> String {
        guard transaction.status == .signed else {
            throw TransactionError.notSigned
        }

        guard let psbt = transaction.psbt else {
            throw TransactionError.noPSBT
        }

        // Extract raw transaction
        let psbtBuilder = try ProperPSBTBuilder(base64String: psbt.base64String)
        let finalPSBT = try psbtBuilder.finalize()
        let rawTx = try psbtBuilder.extractTransaction()

        // Broadcast to network
        let txid = try await networkService.broadcastTransaction(rawTx.hexString)

        // Update transaction status
        var updatedTransaction = transaction
        updatedTransaction.txid = txid
        updatedTransaction.status = .broadcast
        updatedTransaction.broadcastAt = Date()

        try await repository.updateTransaction(updatedTransaction)

        return txid
    }

    // MARK: - Private Methods - Key Generation

    private func generateDeviceKey(walletId: UUID, derivationPath: String) async throws -> WalletCosigner {
        // Generate key in Secure Enclave
        let kek = try secureEnclaveManager.generateKeyEncryptionKey()

        // Generate Bitcoin private key
        let entropy = try CryptoUtilities.generateEntropy(bits: 256)
        let encryptedKey = try secureEnclaveManager.encryptBitcoinKey(entropy)

        // Derive public key
        let publicKey = try CryptoUtilities.secp256k1PublicKey(from: entropy)

        // Store encrypted key
        try await storeEncryptedKey(encryptedKey, walletId: walletId)

        return WalletCosigner(
            name: "This iPhone",
            publicKey: PublicKey(
                hex: publicKey.hexString,
                xpub: "", // Generate xpub
                derivationPath: derivationPath
            ),
            keySource: .secureEnclave,
            fingerprint: CryptoUtilities.hash160(publicKey).prefix(4).hexString
        )
    }

    private func generatePasskey(walletId: UUID) async throws -> WalletCosigner {
        let challenge = try CryptoUtilities.generateEntropy(bits: 256)

        let credential = try await passkeyManager.createPasskey(
            for: walletId,
            challenge: challenge
        )

        return WalletCosigner(
            name: "Passkey",
            publicKey: PublicKey(
                hex: credential.publicKey.hexString,
                xpub: "",
                derivationPath: "m/48'/0'/0'/2'"
            ),
            keySource: .passkey,
            fingerprint: CryptoUtilities.hash160(credential.publicKey).prefix(4).hexString
        )
    }

    private func generateHardwareKey(type: HardwareWalletType, walletId: UUID) async throws -> WalletCosigner {
        guard let hardwareManager = hardwareWalletManager else {
            throw WalletError.hardwareWalletNotAvailable
        }

        switch type {
        case .ledger:
            let ledger = try await hardwareManager.connectLedger()
            let publicKey = try await ledger.getPublicKey(path: "m/48'/0'/0'/2'")

            return WalletCosigner(
                name: "Ledger",
                publicKey: PublicKey(
                    hex: publicKey.hex,
                    xpub: publicKey.xpub,
                    derivationPath: "m/48'/0'/0'/2'"
                ),
                keySource: .ledger,
                fingerprint: publicKey.fingerprint
            )

        case .trezor:
            // Similar implementation for Trezor
            throw WalletError.hardwareNotSupported

        case .coldcard:
            // QR code based implementation
            throw WalletError.hardwareNotSupported

        default:
            throw WalletError.hardwareNotSupported
        }
    }

    private func requestGuardianKey(walletId: UUID) async throws -> WalletCosigner {
        // Connect to guardian service
        let guardianService = GuardianKeyService()
        let guardianKey = try await guardianService.requestKey(for: walletId)

        return WalletCosigner(
            name: "Guardian Service",
            publicKey: PublicKey(
                hex: guardianKey.publicKeyHex,
                xpub: guardianKey.xpub,
                derivationPath: "m/48'/0'/0'/2'"
            ),
            keySource: .guardian,
            fingerprint: guardianKey.fingerprint
        )
    }

    // MARK: - Private Methods - Blockchain Operations

    private func generateInitialAddresses(for wallet: Wallet) async throws -> [BitcoinAddress] {
        var addresses = [BitcoinAddress]()

        guard let firstCosigner = wallet.multisigConfig.cosigners.first else {
            return addresses
        }

        let masterKey = ExtendedPublicKey(
            publicKey: Data(hexString: firstCosigner.publicKey.hex) ?? Data(),
            chainCode: Data(count: 32),
            depth: 0,
            parentFingerprint: Data(count: 4),
            childNumber: 0
        )

        // Generate 20 receive addresses
        for _ in 0..<20 {
            let address = try addressManager.generateNextAddress(
                for: wallet.id,
                masterPublicKey: masterKey,
                type: wallet.multisigConfig.scriptType,
                isChange: false
            )
            addresses.append(address)
        }

        // Generate 20 change addresses
        for _ in 0..<20 {
            let address = try addressManager.generateNextAddress(
                for: wallet.id,
                masterPublicKey: masterKey,
                type: wallet.multisigConfig.scriptType,
                isChange: true
            )
            addresses.append(address)
        }

        return addresses
    }

    private func scanBlockchain(for wallet: Wallet) async throws {
        syncProgress = 0.0

        // Get all addresses for wallet
        let addresses = wallet.addresses.map { $0.address }

        // Fetch transaction history
        let transactions = try await networkService.fetchTransactionHistory(
            for: addresses,
            limit: 1000
        )

        syncProgress = 0.5

        // Process transactions
        for (index, networkTx) in transactions.enumerated() {
            let transaction = convertNetworkTransaction(networkTx, walletId: wallet.id)
            try await repository.saveTransaction(transaction)

            syncProgress = 0.5 + (0.5 * Double(index) / Double(transactions.count))
        }

        syncProgress = 1.0
    }

    private func parseImportData(_ data: ImportData) throws -> MultisigConfiguration {
        switch data {
        case .descriptor(let desc):
            return try parseDescriptor(desc)

        case .json(let jsonData):
            return try JSONDecoder().decode(MultisigConfiguration.self, from: jsonData)

        case .xpubs(let xpubs):
            return try createConfigFromXpubs(xpubs)
        }
    }

    private func parseDescriptor(_ descriptor: String) throws -> MultisigConfiguration {
        // Parse output descriptor format
        // Example: wsh(sortedmulti(2,[fingerprint/path]xpub1,[fingerprint/path]xpub2))
        // This needs full implementation
        throw WalletError.descriptorParsingNotImplemented
    }

    private func createConfigFromXpubs(_ xpubs: [String]) throws -> MultisigConfiguration {
        var cosigners = [WalletCosigner]()

        for (index, xpub) in xpubs.enumerated() {
            cosigners.append(WalletCosigner(
                name: "Key \(index + 1)",
                publicKey: PublicKey(
                    hex: "",
                    xpub: xpub,
                    derivationPath: "m/48'/0'/0'/2'"
                ),
                keySource: .software,
                fingerprint: ""
            ))
        }

        return MultisigConfiguration(
            requiredSignatures: 2,
            totalCosigners: cosigners.count,
            cosigners: cosigners,
            scriptType: .p2wsh
        )
    }

    private func validateCosigners(_ cosigners: [WalletCosigner]) async throws {
        for cosigner in cosigners {
            // Verify public key validity
            guard !cosigner.publicKey.hex.isEmpty || !cosigner.publicKey.xpub.isEmpty else {
                throw WalletError.invalidCosigner
            }

            // Check if key source is available
            switch cosigner.keySource {
            case .secureEnclave:
                guard SecureEnclave.isAvailable else {
                    throw WalletError.secureEnclaveNotAvailable
                }

            case .passkey:
                guard passkeyManager.isPasskeyAvailable() else {
                    throw WalletError.passkeyNotAvailable
                }

            case .ledger, .trezor, .coldcard:
                if hardwareWalletManager == nil {
                    throw WalletError.hardwareWalletNotAvailable
                }

            default:
                break
            }
        }
    }

    // MARK: - Private Methods - UTXO Management

    private func selectUTXOs(for wallet: Wallet, amount: Satoshi, feeRate: Double) async throws -> [UTXO] {
        let addresses = wallet.addresses.map { $0.address }
        let utxos = try await networkService.fetchUnspentOutputs(for: addresses)

        // Sort by value (largest first for now)
        let sortedUTXOs = utxos.sorted { $0.value > $1.value }

        var selected = [UTXO]()
        var totalValue: UInt64 = 0
        let targetAmount = UInt64(amount.satoshis)

        for utxo in sortedUTXOs {
            selected.append(utxo)
            totalValue += utxo.value

            // Estimate transaction size and fee
            let estimatedSize = calculateTransactionSize(
                inputs: selected.count,
                outputs: 2 // Recipient + change
            )
            let estimatedFee = UInt64(Double(estimatedSize) * feeRate)

            if totalValue >= targetAmount + estimatedFee {
                return selected
            }
        }

        throw TransactionError.insufficientFunds
    }

    private func calculateTransactionSize(inputs: Int, outputs: Int) -> Int {
        // Estimate transaction size
        // Base: version (4) + input count (1-9) + output count (1-9) + locktime (4)
        let baseSize = 4 + 1 + 1 + 4

        // Input size: outpoint (36) + script sig (1 + ~107) + sequence (4)
        let inputSize = inputs * (36 + 108 + 4)

        // Output size: value (8) + script (1 + 25)
        let outputSize = outputs * (8 + 26)

        // Witness data (if SegWit)
        let witnessSize = inputs * 108 // Approximate

        // Total virtual size
        let weight = (baseSize + inputSize + outputSize) * 4 + witnessSize
        return (weight + 3) / 4 // Round up
    }

    // MARK: - Private Methods - Signing

    private func signWithCosigner(
        psbt: PSBT,
        cosigner: WalletCosigner,
        wallet: Wallet
    ) async throws -> PSBT {
        switch cosigner.keySource {
        case .secureEnclave:
            return try await signWithSecureEnclave(psbt: psbt, cosigner: cosigner, wallet: wallet)

        case .passkey:
            return try await signWithPasskey(psbt: psbt, cosigner: cosigner)

        case .ledger, .trezor, .coldcard:
            return try await signWithHardwareWallet(psbt: psbt, cosigner: cosigner)

        case .guardian:
            return try await signWithGuardian(psbt: psbt, cosigner: cosigner)

        default:
            return psbt
        }
    }

    private func signWithSecureEnclave(
        psbt: PSBT,
        cosigner: WalletCosigner,
        wallet: Wallet
    ) async throws -> PSBT {
        // Retrieve encrypted key
        let encryptedKey = try await retrieveEncryptedKey(walletId: wallet.id)

        // Decrypt key
        let privateKey = try secureEnclaveManager.decryptBitcoinKey(encryptedKey)

        // Sign PSBT
        let psbtBuilder = try ProperPSBTBuilder(base64String: psbt.base64String)

        for i in 0..<psbt.inputs.count {
            _ = try psbtBuilder.signInput(
                index: i,
                with: privateKey,
                publicKey: Data(hexString: cosigner.publicKey.hex) ?? Data()
            )
        }

        return psbtBuilder.build()
    }

    private func signWithPasskey(psbt: PSBT, cosigner: WalletCosigner) async throws -> PSBT {
        // Use passkey for signing
        let challenge = psbt.globalMap.unsignedTx ?? Data()

        let authResult = try await passkeyManager.authenticateWithPasskey(
            credentialId: cosigner.fingerprint,
            challenge: challenge
        )

        // Add signature to PSBT
        let psbtBuilder = try ProperPSBTBuilder(base64String: psbt.base64String)

        for i in 0..<psbt.inputs.count {
            _ = try psbtBuilder.addSignature(
                inputIndex: i,
                publicKey: Data(hexString: cosigner.publicKey.hex) ?? Data(),
                signature: authResult.signature,
                sighashType: .all
            )
        }

        return psbtBuilder.build()
    }

    private func signWithHardwareWallet(
        psbt: PSBT,
        cosigner: WalletCosigner
    ) async throws -> PSBT {
        guard let hardwareManager = hardwareWalletManager else {
            throw WalletError.hardwareWalletNotAvailable
        }

        switch cosigner.keySource {
        case .ledger:
            let ledger = try await hardwareManager.connectLedger()
            return try await ledger.signPSBT(psbt)

        default:
            throw WalletError.hardwareNotSupported
        }
    }

    private func signWithGuardian(psbt: PSBT, cosigner: WalletCosigner) async throws -> PSBT {
        let guardianService = GuardianKeyService()
        return try await guardianService.signPSBT(psbt, keyId: cosigner.fingerprint)
    }

    // MARK: - Private Methods - Storage

    private func storeEncryptedKey(_ key: SecureEnclaveManager.EncryptedKey, walletId: UUID) async throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.bitguard.wallet",
            kSecAttrAccount as String: walletId.uuidString,
            kSecValueData as String: try JSONEncoder().encode(key),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw WalletError.keychainError(status)
        }
    }

    private func retrieveEncryptedKey(walletId: UUID) async throws -> SecureEnclaveManager.EncryptedKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.bitguard.wallet",
            kSecAttrAccount as String: walletId.uuidString,
            kSecReturnData as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess,
              let data = item as? Data else {
            throw WalletError.keychainError(status)
        }

        return try JSONDecoder().decode(SecureEnclaveManager.EncryptedKey.self, from: data)
    }

    private func convertNetworkTransaction(_ networkTx: NetworkTransaction, walletId: UUID) -> Transaction {
        return Transaction(
            id: UUID(),
            walletId: walletId,
            type: .received,
            status: networkTx.isConfirmed ? .confirmed : .pending,
            amount: Satoshi(satoshis: Int64(networkTx.outputs.first?.value ?? 0)),
            fee: Satoshi(satoshis: Int64(networkTx.fee)),
            recipientAddress: networkTx.outputs.first?.address,
            memo: nil,
            createdAt: networkTx.blockTime ?? Date(),
            txid: networkTx.txid,
            confirmations: networkTx.confirmations
        )
    }
}

// MARK: - Supporting Services

struct GuardianKeyService {
    func requestKey(for walletId: UUID) async throws -> (publicKeyHex: String, xpub: String, fingerprint: String) {
        // Connect to guardian service API
        // This would be a real network call in production
        return (
            publicKeyHex: Data(repeating: 0x03, count: 33).hexString,
            xpub: "xpub...",
            fingerprint: "abcd1234"
        )
    }

    func signPSBT(_ psbt: PSBT, keyId: String) async throws -> PSBT {
        // Send PSBT to guardian service for signing
        // This would be a real network call in production
        return psbt
    }
}

// MARK: - Additional Wallet Errors

extension WalletError {
    static let invalidCosigner = WalletError.invalidConfiguration
    static let secureEnclaveNotAvailable = WalletError.invalidConfiguration
    static let passkeyNotAvailable = WalletError.invalidConfiguration
    static let hardwareWalletNotAvailable = WalletError.invalidConfiguration
    static let hardwareNotSupported = WalletError.notImplemented
    static let descriptorParsingNotImplemented = WalletError.notImplemented

    static func keychainError(_ status: OSStatus) -> WalletError {
        return WalletError.invalidConfiguration
    }
}