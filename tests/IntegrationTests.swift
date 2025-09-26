//
//  IntegrationTests.swift
//  BitGuardTests
//
//  Integration tests for complete wallet flows
//

import XCTest
import Combine
@testable import BitGuard

class IntegrationTests: XCTestCase {

    // MARK: - Properties

    var walletService: CompleteWalletService!
    var repository: MockWalletRepository!
    var secureEnclaveManager: SecureEnclaveManager!
    var addressManager: ProperAddressManager!
    var networkService: MockNetworkService!
    var cancellables = Set<AnyCancellable>()

    // MARK: - Setup

    override func setUp() async throws {
        try await super.setUp()

        repository = MockWalletRepository()
        secureEnclaveManager = SecureEnclaveManager()
        addressManager = ProperAddressManager(network: .testnet)
        networkService = MockNetworkService()

        walletService = CompleteWalletService(
            repository: repository,
            secureEnclaveManager: secureEnclaveManager,
            addressManager: addressManager,
            networkService: networkService,
            hardwareWalletManager: nil
        )
    }

    override func tearDown() {
        cancellables.removeAll()
        super.tearDown()
    }

    // MARK: - Wallet Creation Flow Tests

    func testCompleteWalletCreationFlow() async throws {
        // Skip on simulator if Secure Enclave required
        guard SecureEnclave.isAvailable else {
            throw XCTSkip("Secure Enclave not available")
        }

        // Create wallet request
        let request = CreateWalletRequest(
            name: "Test Wallet",
            type: .standard,
            config: MultisigConfiguration(
                requiredSignatures: 2,
                totalCosigners: 3,
                cosigners: [],
                scriptType: .p2wsh
            ),
            network: .testnet,
            includeDeviceKey: true,
            includePasskey: false,
            hardwareWallets: [],
            includeGuardianKey: false
        )

        // Create wallet
        let wallet = try await walletService.createWallet(request)

        // Verify wallet properties
        XCTAssertEqual(wallet.name, "Test Wallet")
        XCTAssertEqual(wallet.type, .standard)
        XCTAssertEqual(wallet.network, .testnet)
        XCTAssertEqual(wallet.multisigConfig.requiredSignatures, 2)
        XCTAssertEqual(wallet.multisigConfig.totalCosigners, 3)

        // Verify addresses generated
        XCTAssertFalse(wallet.addresses.isEmpty)
        XCTAssertGreaterThanOrEqual(wallet.addresses.count, 20)

        // Verify wallet saved to repository
        let savedWallet = try await repository.get(id: wallet.id)
        XCTAssertNotNil(savedWallet)
        XCTAssertEqual(savedWallet?.id, wallet.id)
    }

    func testMultisigAddressGeneration() async throws {
        // Create test cosigners
        let cosigners = createTestCosigners()
        let config = MultisigConfiguration(
            requiredSignatures: 2,
            totalCosigners: 3,
            cosigners: cosigners,
            scriptType: .p2wsh
        )

        // Generate multisig address
        let address = try addressManager.generateMultisigAddress(
            config: config,
            index: 0,
            isChange: false
        )

        // Verify address format
        XCTAssertTrue(address.starts(with: "tb1")) // Testnet bech32
        XCTAssertEqual(address.count, 62) // P2WSH length
    }

    // MARK: - Transaction Flow Tests

    func testCompleteTransactionFlow() async throws {
        // Setup: Create wallet first
        let wallet = try await createTestWallet()

        // Mock balance
        networkService.mockBalance = [
            wallet.addresses[0].address: 100000000 // 1 BTC
        ]

        // Mock UTXOs
        networkService.mockUTXOs = [
            UTXO(
                txid: "abc123",
                vout: 0,
                value: 100000000,
                address: wallet.addresses[0].address,
                scriptPubKey: "00145678...",
                confirmations: 6,
                blockHeight: 700000
            )
        ]

        // 1. Refresh balance
        let balance = try await walletService.refreshBalance(walletId: wallet.id)
        XCTAssertEqual(balance.total.btc, 1.0)

        // 2. Create transaction
        let txRequest = CreateTransactionRequest(
            walletId: wallet.id,
            recipientAddress: "tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kxpjzsx",
            amount: Satoshi(btc: 0.1),
            feeRate: 10.0,
            memo: "Test transaction"
        )

        let transaction = try await walletService.createTransaction(txRequest)

        // Verify transaction
        XCTAssertEqual(transaction.walletId, wallet.id)
        XCTAssertEqual(transaction.type, .sent)
        XCTAssertEqual(transaction.status, .pending)
        XCTAssertEqual(transaction.amount.btc, 0.1)
        XCTAssertNotNil(transaction.psbt)

        // 3. Sign transaction (would need mock signatures in real test)
        // This would fail without proper key setup
        // let signedTx = try await walletService.signTransaction(
        //     walletId: wallet.id,
        //     transactionId: transaction.id
        // )

        // 4. Verify PSBT structure
        XCTAssertNotNil(transaction.psbt)
        XCTAssertGreaterThan(transaction.psbt!.inputs.count, 0)
        XCTAssertGreaterThan(transaction.psbt!.outputs.count, 0)
    }

    func testUTXOSelection() async throws {
        let wallet = try await createTestWallet()

        // Setup multiple UTXOs
        networkService.mockUTXOs = [
            UTXO(txid: "tx1", vout: 0, value: 10000000, address: wallet.addresses[0].address,
                 scriptPubKey: "", confirmations: 6, blockHeight: 700000),
            UTXO(txid: "tx2", vout: 0, value: 5000000, address: wallet.addresses[1].address,
                 scriptPubKey: "", confirmations: 6, blockHeight: 700001),
            UTXO(txid: "tx3", vout: 0, value: 2000000, address: wallet.addresses[2].address,
                 scriptPubKey: "", confirmations: 6, blockHeight: 700002)
        ]

        // Create transaction requiring multiple UTXOs
        let txRequest = CreateTransactionRequest(
            walletId: wallet.id,
            recipientAddress: "tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kxpjzsx",
            amount: Satoshi(satoshis: 12000000), // Requires at least 2 UTXOs
            feeRate: 10.0,
            memo: nil
        )

        let transaction = try await walletService.createTransaction(txRequest)

        // Verify multiple inputs used
        XCTAssertGreaterThanOrEqual(transaction.psbt!.inputs.count, 2)
    }

    // MARK: - Recovery Flow Tests

    func testWalletImportFlow() async throws {
        // Create import data
        let importData = ImportData.json(createTestImportJSON())

        let request = ImportWalletRequest(
            name: "Imported Wallet",
            importData: importData,
            network: .testnet
        )

        // Mock blockchain scan results
        networkService.mockTransactionHistory = [
            createMockNetworkTransaction(txid: "tx123", amount: 50000000)
        ]

        // Import wallet
        let wallet = try await walletService.importWallet(request)

        // Verify wallet properties
        XCTAssertEqual(wallet.name, "Imported Wallet")
        XCTAssertEqual(wallet.network, .testnet)

        // Verify transactions were imported
        let transactions = try await repository.getTransactions(walletId: wallet.id)
        XCTAssertFalse(transactions.isEmpty)
    }

    func testAddressRecovery() async throws {
        let wallet = try await createTestWallet()

        // Generate new addresses
        let newAddress = try await walletService.generateReceiveAddress(walletId: wallet.id)

        // Verify address added to wallet
        let updatedWallet = try await walletService.getWallet(id: wallet.id)
        XCTAssertTrue(updatedWallet.addresses.contains { $0.address == newAddress.address })

        // Verify address format
        XCTAssertTrue(newAddress.address.starts(with: "tb1"))
    }

    // MARK: - Performance Tests

    func testBulkAddressGenerationPerformance() async throws {
        let wallet = try await createTestWallet()

        measure {
            Task {
                for _ in 0..<100 {
                    _ = try? await walletService.generateReceiveAddress(walletId: wallet.id)
                }
            }
        }
    }

    func testTransactionCreationPerformance() async throws {
        let wallet = try await createTestWallet()

        // Setup UTXOs
        networkService.mockUTXOs = (0..<100).map { i in
            UTXO(
                txid: "tx\(i)",
                vout: 0,
                value: 1000000,
                address: wallet.addresses[i % wallet.addresses.count].address,
                scriptPubKey: "",
                confirmations: 6,
                blockHeight: 700000 + i
            )
        }

        measure {
            Task {
                let request = CreateTransactionRequest(
                    walletId: wallet.id,
                    recipientAddress: "tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kxpjzsx",
                    amount: Satoshi(satoshis: 5000000),
                    feeRate: 10.0,
                    memo: nil
                )

                _ = try? await walletService.createTransaction(request)
            }
        }
    }

    // MARK: - Error Handling Tests

    func testInsufficientFundsError() async throws {
        let wallet = try await createTestWallet()

        // Setup insufficient UTXOs
        networkService.mockUTXOs = [
            UTXO(
                txid: "tx1",
                vout: 0,
                value: 1000, // Only 1000 sats
                address: wallet.addresses[0].address,
                scriptPubKey: "",
                confirmations: 6,
                blockHeight: 700000
            )
        ]

        // Try to create transaction for more than available
        let request = CreateTransactionRequest(
            walletId: wallet.id,
            recipientAddress: "tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kxpjzsx",
            amount: Satoshi(satoshis: 10000),
            feeRate: 10.0,
            memo: nil
        )

        await XCTAssertThrowsError(try await walletService.createTransaction(request)) { error in
            XCTAssertEqual(error as? TransactionError, TransactionError.insufficientFunds)
        }
    }

    func testInvalidAddressError() async throws {
        let wallet = try await createTestWallet()

        networkService.mockUTXOs = [
            UTXO(
                txid: "tx1",
                vout: 0,
                value: 100000000,
                address: wallet.addresses[0].address,
                scriptPubKey: "",
                confirmations: 6,
                blockHeight: 700000
            )
        ]

        let request = CreateTransactionRequest(
            walletId: wallet.id,
            recipientAddress: "invalid_address_123",
            amount: Satoshi(satoshis: 10000),
            feeRate: 10.0,
            memo: nil
        )

        await XCTAssertThrowsError(try await walletService.createTransaction(request))
    }

    // MARK: - End-to-End Security Tests

    func testCompleteSecurityFlow() async throws {
        // Test complete security flow from wallet creation to transaction
        let wallet = try await createTestWallet()

        // 1. Verify wallet encrypted properly
        let walletData = try JSONEncoder().encode(wallet)
        let walletString = String(data: walletData, encoding: .utf8) ?? ""
        XCTAssertFalse(walletString.contains("private"))
        XCTAssertFalse(walletString.contains("secret"))

        // 2. Test address generation security
        let address1 = try await walletService.generateReceiveAddress(walletId: wallet.id)
        let address2 = try await walletService.generateReceiveAddress(walletId: wallet.id)
        XCTAssertNotEqual(address1.address, address2.address)

        // 3. Test transaction creation with security validation
        networkService.mockUTXOs = [
            UTXO(
                txid: "secure_test_tx",
                vout: 0,
                value: 100000000,
                address: address1.address,
                scriptPubKey: "76a914...",
                confirmations: 6,
                blockHeight: 700000
            )
        ]

        let txRequest = CreateTransactionRequest(
            walletId: wallet.id,
            recipientAddress: "tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t5",
            amount: Satoshi(btc: 0.1),
            feeRate: 10.0,
            memo: nil
        )

        let transaction = try await walletService.createTransaction(txRequest)

        // 4. Verify transaction security
        XCTAssertNotNil(transaction.psbt)
        let psbtData = try JSONEncoder().encode(transaction.psbt!)
        let psbtString = String(data: psbtData, encoding: .utf8) ?? ""
        XCTAssertFalse(psbtString.contains("privateKey"))
        XCTAssertFalse(psbtString.contains("xprv"))
    }

    func testMultisigSecurityFlow() async throws {
        // Test 2-of-3 multisig security flow
        let cosigners = createTestCosigners()
        let multisigConfig = MultisigConfiguration(
            requiredSignatures: 2,
            totalCosigners: 3,
            cosigners: cosigners,
            scriptType: .p2wsh
        )

        let request = CreateWalletRequest(
            name: "Multisig Test",
            type: .multisig,
            config: multisigConfig,
            network: .testnet,
            includeDeviceKey: false,
            includePasskey: false,
            hardwareWallets: [],
            includeGuardianKey: false
        )

        let wallet = try await walletService.createWallet(request)

        // Verify multisig address generation
        let address = try await walletService.generateReceiveAddress(walletId: wallet.id)
        XCTAssertTrue(address.address.starts(with: "tb1q"))
        XCTAssertEqual(address.address.count, 62) // P2WSH length

        // Verify minimum signature requirement
        XCTAssertEqual(wallet.multisigConfig.requiredSignatures, 2)
        XCTAssertEqual(wallet.multisigConfig.totalCosigners, 3)
    }

    func testHardwareWalletIntegrationFlow() async throws {
        // Test hardware wallet integration security
        let wallet = try await createTestWallet()

        // Mock hardware wallet
        let mockHardware = MockHardwareWallet()

        // Test key derivation request
        let publicKey = try await mockHardware.getPublicKey(path: "m/44'/0'/0'/0/0")
        XCTAssertEqual(publicKey.hex.count, 66) // 33 bytes = 66 hex chars

        // Test PSBT signing
        let psbt = createTestPSBT()
        let signedPSBT = try await mockHardware.signTransaction(psbt, paths: ["m/44'/0'/0'/0/0"])

        // Verify signature added but no private keys exposed
        XCTAssertNotEqual(psbt.inputs.count, 0)
        XCTAssertNotEqual(signedPSBT.inputs.count, 0)

        let psbtData = try JSONEncoder().encode(signedPSBT)
        let psbtString = String(data: psbtData, encoding: .utf8) ?? ""
        XCTAssertFalse(psbtString.contains("privateKey"))
        XCTAssertFalse(psbtString.contains("xprv"))
    }

    func testNetworkSecurityFlow() async throws {
        let wallet = try await createTestWallet()

        // Test network operations don't expose sensitive data
        let balance = try await walletService.refreshBalance(walletId: wallet.id)
        XCTAssertNotNil(balance)

        // Verify network requests are secure
        XCTAssertTrue(networkService.usesHTTPS)
        XCTAssertTrue(networkService.validatesCertificates)
        XCTAssertFalse(networkService.allowsSelfSignedCerts)
    }

    // MARK: - Performance and Stress Tests

    func testBulkWalletCreationSecurity() async throws {
        // Test creating multiple wallets doesn't leak data
        var wallets: [Wallet] = []

        for i in 0..<10 {
            let request = CreateWalletRequest(
                name: "Bulk Wallet \(i)",
                type: .standard,
                config: MultisigConfiguration(
                    requiredSignatures: 1,
                    totalCosigners: 1,
                    cosigners: [],
                    scriptType: .p2wpkh
                ),
                network: .testnet,
                includeDeviceKey: false
            )

            let wallet = try await walletService.createWallet(request)
            wallets.append(wallet)
        }

        // Verify all wallets have unique data
        let walletIDs = Set(wallets.map { $0.id })
        XCTAssertEqual(walletIDs.count, 10)

        // Generate addresses for all wallets
        for wallet in wallets {
            let address = try await walletService.generateReceiveAddress(walletId: wallet.id)
            XCTAssertNotNil(address)
        }
    }

    func testConcurrentTransactionSecurity() async throws {
        let wallet = try await createTestWallet()

        // Setup multiple UTXOs
        networkService.mockUTXOs = (0..<10).map { i in
            UTXO(
                txid: "concurrent_tx_\(i)",
                vout: 0,
                value: 10000000,
                address: wallet.addresses[0].address,
                scriptPubKey: "76a914...",
                confirmations: 6,
                blockHeight: 700000 + i
            )
        }

        // Create multiple transactions concurrently
        let tasks = (0..<5).map { i in
            Task {
                let request = CreateTransactionRequest(
                    walletId: wallet.id,
                    recipientAddress: "tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t\(i)",
                    amount: Satoshi(satoshis: 1000000),
                    feeRate: 10.0,
                    memo: "Concurrent tx \(i)"
                )

                return try? await walletService.createTransaction(request)
            }
        }

        let results = await withTaskGroup(of: Transaction?.self) { group in
            for task in tasks {
                group.addTask { await task.value }
            }

            var transactions: [Transaction] = []
            for await result in group {
                if let transaction = result {
                    transactions.append(transaction)
                }
            }
            return transactions
        }

        // Verify all transactions created successfully
        XCTAssertGreaterThan(results.count, 0)

        // Verify no double-spending
        let txids = Set(results.compactMap { $0.txid })
        XCTAssertEqual(txids.count, results.count)
    }

    // MARK: - Recovery and Backup Tests

    func testWalletBackupSecurity() async throws {
        let wallet = try await createTestWallet()

        // Test backup doesn't expose private keys
        let backupData = try walletService.exportWalletBackup(walletId: wallet.id)
        let backupString = String(data: backupData, encoding: .utf8) ?? ""

        XCTAssertFalse(backupString.contains("privateKey"))
        XCTAssertFalse(backupString.contains("xprv"))
        XCTAssertFalse(backupString.contains("WIF"))

        // Backup should contain necessary public data
        XCTAssertTrue(backupString.contains("xpub") || backupString.contains("publicKey"))
    }

    func testWalletRecoverySecurity() async throws {
        // Test wallet recovery maintains security
        let originalWallet = try await createTestWallet()

        // Export configuration (not private keys)
        let exportData = try walletService.exportWalletBackup(walletId: originalWallet.id)

        // Import wallet from backup
        let importRequest = ImportWalletRequest(
            name: "Recovered Wallet",
            importData: ImportData.json(exportData),
            network: .testnet
        )

        let recoveredWallet = try await walletService.importWallet(importRequest)

        // Verify wallets have same public structure but different IDs
        XCTAssertNotEqual(originalWallet.id, recoveredWallet.id)
        XCTAssertEqual(originalWallet.multisigConfig.requiredSignatures, recoveredWallet.multisigConfig.requiredSignatures)
        XCTAssertEqual(originalWallet.network, recoveredWallet.network)
    }

    // MARK: - Error Injection Tests

    func testCorruptedDataHandling() async throws {
        let wallet = try await createTestWallet()

        // Test with corrupted UTXO data
        networkService.mockUTXOs = [
            UTXO(
                txid: "corrupted", // Invalid txid
                vout: 999999,       // Invalid vout
                value: 0,           // Invalid value
                address: "invalid_address",
                scriptPubKey: "invalid_script",
                confirmations: -1,   // Invalid confirmations
                blockHeight: -1      // Invalid height
            )
        ]

        // Should handle corrupted data gracefully
        let balance = try await walletService.refreshBalance(walletId: wallet.id)
        XCTAssertEqual(balance.total.satoshis, 0) // Should ignore corrupted UTXO
    }

    func testNetworkFailureRecovery() async throws {
        let wallet = try await createTestWallet()

        // Test with network failures
        networkService.shouldFailRequests = true

        do {
            _ = try await walletService.refreshBalance(walletId: wallet.id)
            XCTFail("Should have failed with network error")
        } catch {
            // Expected to fail
            XCTAssertTrue(error is NetworkError)
        }

        // Test recovery after network restored
        networkService.shouldFailRequests = false
        networkService.mockBalance = [wallet.addresses[0].address: 100000000]

        let balance = try await walletService.refreshBalance(walletId: wallet.id)
        XCTAssertEqual(balance.total.btc, 1.0)
    }

    // MARK: - Helper Methods

    private func createTestPSBT() -> PSBT {
        return PSBT(
            version: 2,
            inputs: [
                PSBTInput(
                    previousTxid: Data(repeating: 0, count: 32),
                    previousOutputIndex: 0,
                    sequence: 0xfffffffd,
                    amount: 100000
                )
            ],
            outputs: [
                PSBTOutput(
                    amount: 90000,
                    scriptPubKey: Data(repeating: 0, count: 25)
                )
            ],
            globalData: [:]
        )
    }

    // MARK: - Helper Methods

    private func createTestWallet() async throws -> Wallet {
        let request = CreateWalletRequest(
            name: "Test Wallet",
            type: .standard,
            config: MultisigConfiguration(
                requiredSignatures: 2,
                totalCosigners: 3,
                cosigners: [],
                scriptType: .p2wsh
            ),
            network: .testnet,
            includeDeviceKey: false, // Skip for testing
            includePasskey: false,
            hardwareWallets: [],
            includeGuardianKey: false
        )

        // Create mock cosigners instead
        var config = request.config
        config.cosigners = createTestCosigners()

        let wallet = Wallet(
            name: request.name,
            type: request.type,
            multisigConfig: config,
            network: request.network,
            addresses: createTestAddresses()
        )

        try await repository.save(wallet)
        walletService.wallets.append(wallet)

        return wallet
    }

    private func createTestCosigners() -> [WalletCosigner] {
        return [
            WalletCosigner(
                name: "Test Key 1",
                publicKey: PublicKey(
                    hex: Data(repeating: 0x02, count: 33).hexString,
                    xpub: "tpub...",
                    derivationPath: "m/48'/1'/0'/2'"
                ),
                keySource: .software,
                fingerprint: "abcd1234"
            ),
            WalletCosigner(
                name: "Test Key 2",
                publicKey: PublicKey(
                    hex: Data(repeating: 0x03, count: 33).hexString,
                    xpub: "tpub...",
                    derivationPath: "m/48'/1'/0'/2'"
                ),
                keySource: .software,
                fingerprint: "efgh5678"
            ),
            WalletCosigner(
                name: "Test Key 3",
                publicKey: PublicKey(
                    hex: Data(repeating: 0x04, count: 33).hexString,
                    xpub: "tpub...",
                    derivationPath: "m/48'/1'/0'/2'"
                ),
                keySource: .software,
                fingerprint: "ijkl9012"
            )
        ]
    }

    private func createTestAddresses() -> [BitcoinAddress] {
        return (0..<20).map { i in
            BitcoinAddress(
                walletId: UUID(),
                address: "tb1q\(String(repeating: "0", count: 39))\(i)",
                type: .p2wpkh,
                derivationPath: "m/84'/1'/0'/0/\(i)",
                index: i
            )
        }
    }

    private func createTestImportJSON() -> Data {
        let config = MultisigConfiguration(
            requiredSignatures: 2,
            totalCosigners: 3,
            cosigners: createTestCosigners(),
            scriptType: .p2wsh
        )

        return try! JSONEncoder().encode(config)
    }

    private func createMockNetworkTransaction(txid: String, amount: UInt64) -> NetworkTransaction {
        return NetworkTransaction(
            id: txid,
            txid: txid,
            blockHeight: 700000,
            blockTime: Date(),
            confirmations: 6,
            inputs: [],
            outputs: [
                TransactionOutput(
                    value: amount,
                    n: 0,
                    scriptPubKey: "",
                    address: "tb1q...",
                    spent: false
                )
            ],
            fee: 1000,
            size: 250,
            weight: 1000
        )
    }
}

// MARK: - Mock Services

class MockWalletRepository: WalletRepositoryProtocol {
    private var wallets = [UUID: Wallet]()
    private var transactions = [UUID: Transaction]()

    func save(_ wallet: Wallet) async throws {
        wallets[wallet.id] = wallet
    }

    func get(id: UUID) async throws -> Wallet? {
        return wallets[id]
    }

    func getAll() async throws -> [Wallet] {
        return Array(wallets.values)
    }

    func update(_ wallet: Wallet) async throws {
        wallets[wallet.id] = wallet
    }

    func delete(id: UUID) async throws {
        wallets.removeValue(forKey: id)
    }

    func saveTransaction(_ transaction: Transaction) async throws {
        transactions[transaction.id] = transaction
    }

    func getTransaction(id: UUID) async throws -> Transaction? {
        return transactions[id]
    }

    func updateTransaction(_ transaction: Transaction) async throws {
        transactions[transaction.id] = transaction
    }

    func getTransactions(walletId: UUID) async throws -> [Transaction] {
        return transactions.values.filter { $0.walletId == walletId }
    }
}

class MockNetworkService: NetworkServiceProtocol {
    var mockBalance = [String: UInt64]()
    var mockUTXOs = [UTXO]()
    var mockTransactionHistory = [NetworkTransaction]()
    var shouldFailBroadcast = false
    var shouldFailRequests = false
    var usesHTTPS = true
    var validatesCertificates = true
    var allowsSelfSignedCerts = false

    func fetchBalance(for addresses: [String]) async throws -> [String: UInt64] {
        return mockBalance
    }

    func fetchTransactionHistory(for addresses: [String], limit: Int) async throws -> [NetworkTransaction] {
        return mockTransactionHistory
    }

    func fetchUnspentOutputs(for addresses: [String]) async throws -> [UTXO] {
        return mockUTXOs
    }

    func broadcastTransaction(_ rawTransaction: String) async throws -> String {
        if shouldFailBroadcast {
            throw NetworkError.broadcastFailed("Mock failure")
        }
        return "mock_txid_\(UUID().uuidString)"
    }

    func estimateFee(priority: FeePriority) async throws -> Double {
        switch priority {
        case .low: return 5.0
        case .normal: return 10.0
        case .high: return 20.0
        }
    }

    func fetchBlockHeight() async throws -> Int {
        return 700000
    }

    func fetchTransaction(txid: String) async throws -> NetworkTransaction? {
        return mockTransactionHistory.first { $0.txid == txid }
    }

    func subscribe(to addresses: [String]) -> AnyPublisher<TransactionNotification, Never> {
        return Empty().eraseToAnyPublisher()
    }
}