//
//  WalletRepository.swift
//  BitGuard
//
//  Repository protocol and implementation for wallet persistence.
//

import Foundation
import CoreData
import CryptoKit

// MARK: - Repository Protocol

public protocol WalletRepositoryProtocol {
    func save(_ wallet: Wallet) async throws
    func get(id: UUID) async throws -> Wallet?
    func getAll() async throws -> [Wallet]
    func update(_ wallet: Wallet) async throws
    func delete(id: UUID) async throws

    func saveTransaction(_ transaction: Transaction) async throws
    func getTransaction(id: UUID) async throws -> Transaction?
    func getTransactions(walletId: UUID) async throws -> [Transaction]
    func updateTransaction(_ transaction: Transaction) async throws

    func saveAddress(_ address: BitcoinAddress) async throws
    func getAddresses(walletId: UUID) async throws -> [BitcoinAddress]
    func updateAddress(_ address: BitcoinAddress) async throws
}

// MARK: - Core Data Repository Implementation

public class CoreDataWalletRepository: WalletRepositoryProtocol {

    private let container: NSPersistentContainer
    private let encryptionKey: SymmetricKey

    public init() throws {
        // Initialize Core Data container
        container = NSPersistentContainer(name: "BitGuardModel")

        // Load persistent stores
        let description = NSPersistentStoreDescription()
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        description.setOption(FileProtectionType.complete as NSObject, forKey: NSPersistentStoreFileProtectionKey)
        container.persistentStoreDescriptions = [description]

        container.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Failed to load Core Data: \(error)")
            }
        }

        // Generate or retrieve encryption key from Keychain
        self.encryptionKey = try getOrCreateEncryptionKey()
    }

    // MARK: - Wallet Operations

    public func save(_ wallet: Wallet) async throws {
        let context = container.viewContext

        return try await context.perform {
            let entity = WalletEntity(context: context)
            try self.mapWalletToEntity(wallet, entity: entity)
            try context.save()
        }
    }

    public func get(id: UUID) async throws -> Wallet? {
        let context = container.viewContext
        let request = WalletEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1

        return try await context.perform {
            guard let entity = try context.fetch(request).first else {
                return nil
            }
            return try self.mapEntityToWallet(entity)
        }
    }

    public func getAll() async throws -> [Wallet] {
        let context = container.viewContext
        let request = WalletEntity.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]

        return try await context.perform {
            let entities = try context.fetch(request)
            return try entities.map { try self.mapEntityToWallet($0) }
        }
    }

    public func update(_ wallet: Wallet) async throws {
        let context = container.viewContext
        let request = WalletEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", wallet.id as CVarArg)
        request.fetchLimit = 1

        return try await context.perform {
            guard let entity = try context.fetch(request).first else {
                throw RepositoryError.notFound
            }

            try self.mapWalletToEntity(wallet, entity: entity)
            try context.save()
        }
    }

    public func delete(id: UUID) async throws {
        let context = container.viewContext
        let request = WalletEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)

        return try await context.perform {
            let entities = try context.fetch(request)
            entities.forEach { context.delete($0) }
            try context.save()
        }
    }

    // MARK: - Transaction Operations

    public func saveTransaction(_ transaction: Transaction) async throws {
        let context = container.viewContext

        return try await context.perform {
            let entity = TransactionEntity(context: context)
            try self.mapTransactionToEntity(transaction, entity: entity)
            try context.save()
        }
    }

    public func getTransaction(id: UUID) async throws -> Transaction? {
        let context = container.viewContext
        let request = TransactionEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1

        return try await context.perform {
            guard let entity = try context.fetch(request).first else {
                return nil
            }
            return try self.mapEntityToTransaction(entity)
        }
    }

    public func getTransactions(walletId: UUID) async throws -> [Transaction] {
        let context = container.viewContext
        let request = TransactionEntity.fetchRequest()
        request.predicate = NSPredicate(format: "walletId == %@", walletId as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]

        return try await context.perform {
            let entities = try context.fetch(request)
            return try entities.map { try self.mapEntityToTransaction($0) }
        }
    }

    public func updateTransaction(_ transaction: Transaction) async throws {
        let context = container.viewContext
        let request = TransactionEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", transaction.id as CVarArg)
        request.fetchLimit = 1

        return try await context.perform {
            guard let entity = try context.fetch(request).first else {
                throw RepositoryError.notFound
            }

            try self.mapTransactionToEntity(transaction, entity: entity)
            try context.save()
        }
    }

    // MARK: - Address Operations

    public func saveAddress(_ address: BitcoinAddress) async throws {
        let context = container.viewContext

        return try await context.perform {
            let entity = AddressEntity(context: context)
            try self.mapAddressToEntity(address, entity: entity)
            try context.save()
        }
    }

    public func getAddresses(walletId: UUID) async throws -> [BitcoinAddress] {
        let context = container.viewContext
        let request = AddressEntity.fetchRequest()
        request.predicate = NSPredicate(format: "walletId == %@", walletId as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "index", ascending: true)]

        return try await context.perform {
            let entities = try context.fetch(request)
            return try entities.map { try self.mapEntityToAddress($0) }
        }
    }

    public func updateAddress(_ address: BitcoinAddress) async throws {
        let context = container.viewContext
        let request = AddressEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", address.id as CVarArg)
        request.fetchLimit = 1

        return try await context.perform {
            guard let entity = try context.fetch(request).first else {
                throw RepositoryError.notFound
            }

            try self.mapAddressToEntity(address, entity: entity)
            try context.save()
        }
    }

    // MARK: - Mapping Functions

    private func mapWalletToEntity(_ wallet: Wallet, entity: WalletEntity) throws {
        entity.id = wallet.id
        entity.name = wallet.name
        entity.type = wallet.type.rawValue
        entity.network = wallet.network.rawValue
        entity.createdAt = wallet.createdAt
        entity.updatedAt = wallet.updatedAt

        // Encrypt sensitive data
        let configData = try JSONEncoder().encode(wallet.multisigConfig)
        entity.encryptedConfig = try encrypt(configData)

        // Store balance
        entity.confirmedBalance = wallet.balance.confirmed
        entity.unconfirmedBalance = wallet.balance.unconfirmed
        entity.immatureBalance = wallet.balance.immature

        // Store metadata
        let metadataData = try JSONEncoder().encode(wallet.metadata)
        entity.metadata = metadataData
    }

    private func mapEntityToWallet(_ entity: WalletEntity) throws -> Wallet {
        guard let id = entity.id,
              let name = entity.name,
              let typeString = entity.type,
              let networkString = entity.network,
              let type = WalletType(rawValue: typeString),
              let network = BitcoinNetwork(rawValue: networkString),
              let encryptedConfig = entity.encryptedConfig else {
            throw RepositoryError.invalidData
        }

        // Decrypt configuration
        let configData = try decrypt(encryptedConfig)
        let config = try JSONDecoder().decode(MultisigConfiguration.self, from: configData)

        let balance = Balance(
            confirmed: entity.confirmedBalance,
            unconfirmed: entity.unconfirmedBalance,
            immature: entity.immatureBalance
        )

        var metadata = WalletMetadata()
        if let metadataData = entity.metadata {
            metadata = try JSONDecoder().decode(WalletMetadata.self, from: metadataData)
        }

        return Wallet(
            id: id,
            name: name,
            type: type,
            multisigConfig: config,
            network: network,
            createdAt: entity.createdAt ?? Date(),
            balance: balance,
            addresses: [],  // Load separately
            transactions: [],  // Load separately
            metadata: metadata
        )
    }

    private func mapTransactionToEntity(_ transaction: Transaction, entity: TransactionEntity) throws {
        entity.id = transaction.id
        entity.walletId = transaction.walletId
        entity.txid = transaction.txid
        entity.type = transaction.type.rawValue
        entity.status = transaction.status.rawValue
        entity.fee = transaction.fee
        entity.feeRate = transaction.feeRate
        entity.memo = transaction.memo
        entity.createdAt = transaction.createdAt
        entity.updatedAt = transaction.updatedAt
        entity.broadcastAt = transaction.broadcastAt
        entity.confirmedAt = transaction.confirmedAt
        entity.blockHeight = Int32(transaction.blockHeight ?? 0)
        entity.confirmations = Int32(transaction.confirmations)

        // Encode complex data
        let inputsData = try JSONEncoder().encode(transaction.inputs)
        entity.inputs = inputsData

        let outputsData = try JSONEncoder().encode(transaction.outputs)
        entity.outputs = outputsData

        if let psbt = transaction.psbt {
            entity.psbtData = psbt.serialize()
        }

        let signaturesData = try JSONEncoder().encode(transaction.signatures)
        entity.signatures = signaturesData

        let metadataData = try JSONEncoder().encode(transaction.metadata)
        entity.metadata = metadataData
    }

    private func mapEntityToTransaction(_ entity: TransactionEntity) throws -> Transaction {
        guard let id = entity.id,
              let walletId = entity.walletId,
              let typeString = entity.type,
              let statusString = entity.status,
              let type = TransactionType(rawValue: typeString),
              let status = TransactionStatus(rawValue: statusString) else {
            throw RepositoryError.invalidData
        }

        let inputs = try JSONDecoder().decode([TransactionInput].self, from: entity.inputs ?? Data())
        let outputs = try JSONDecoder().decode([TransactionOutput].self, from: entity.outputs ?? Data())

        var psbt: PSBT?
        if let psbtData = entity.psbtData {
            psbt = try PSBTParser.parse(psbtData)
        }

        let signatures = try JSONDecoder().decode([TransactionSignature].self, from: entity.signatures ?? Data())
        let metadata = try JSONDecoder().decode(TransactionMetadata.self, from: entity.metadata ?? Data())

        return Transaction(
            id: id,
            walletId: walletId,
            txid: entity.txid,
            type: type,
            status: status,
            inputs: inputs,
            outputs: outputs,
            fee: entity.fee,
            feeRate: entity.feeRate,
            memo: entity.memo,
            createdAt: entity.createdAt ?? Date(),
            confirmations: Int(entity.confirmations),
            psbt: psbt,
            signatures: signatures,
            metadata: metadata
        )
    }

    private func mapAddressToEntity(_ address: BitcoinAddress, entity: AddressEntity) throws {
        entity.id = address.id
        entity.walletId = address.walletId
        entity.address = address.address
        entity.type = address.type.rawValue
        entity.derivationPath = address.derivationPath
        entity.index = Int32(address.index)
        entity.isChange = address.isChange
        entity.publicKey = address.publicKey
        entity.redeemScript = address.redeemScript
        entity.witnessScript = address.witnessScript
        entity.label = address.label
        entity.createdAt = address.createdAt
        entity.usedAt = address.usedAt
        entity.confirmedBalance = address.balance.confirmed
        entity.unconfirmedBalance = address.balance.unconfirmed
        entity.transactionCount = Int32(address.transactionCount)
        entity.isUsed = address.isUsed
    }

    private func mapEntityToAddress(_ entity: AddressEntity) throws -> BitcoinAddress {
        guard let id = entity.id,
              let walletId = entity.walletId,
              let address = entity.address,
              let typeString = entity.type,
              let type = AddressType(rawValue: typeString),
              let derivationPath = entity.derivationPath else {
            throw RepositoryError.invalidData
        }

        let balance = Balance(
            confirmed: entity.confirmedBalance,
            unconfirmed: entity.unconfirmedBalance
        )

        return BitcoinAddress(
            id: id,
            walletId: walletId,
            address: address,
            type: type,
            derivationPath: derivationPath,
            index: UInt32(entity.index),
            isChange: entity.isChange,
            publicKey: entity.publicKey,
            redeemScript: entity.redeemScript,
            witnessScript: entity.witnessScript,
            label: entity.label,
            createdAt: entity.createdAt ?? Date(),
            usedAt: entity.usedAt,
            balance: balance,
            transactionCount: Int(entity.transactionCount),
            isUsed: entity.isUsed
        )
    }

    // MARK: - Encryption

    private func getOrCreateEncryptionKey() throws -> SymmetricKey {
        let keyTag = "io.bitguard.repository.encryption"
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag,
            kSecAttrKeyClass as String: kSecAttrKeyClassSymmetric,
            kSecReturnData as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecSuccess,
           let keyData = item as? Data {
            return SymmetricKey(data: keyData)
        }

        // Generate new key
        let key = SymmetricKey(size: .bits256)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: keyTag,
            kSecAttrKeyClass as String: kSecAttrKeyClassSymmetric,
            kSecValueData as String: key.withUnsafeBytes { Data($0) },
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw RepositoryError.encryptionKeyGenerationFailed
        }

        return key
    }

    private func encrypt(_ data: Data) throws -> Data {
        let sealed = try AES.GCM.seal(data, using: encryptionKey)
        return sealed.combined ?? Data()
    }

    private func decrypt(_ data: Data) throws -> Data {
        let sealedBox = try AES.GCM.SealedBox(combined: data)
        return try AES.GCM.open(sealedBox, using: encryptionKey)
    }
}

// MARK: - Core Data Entities

@objc(WalletEntity)
public class WalletEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var type: String?
    @NSManaged public var network: String?
    @NSManaged public var encryptedConfig: Data?
    @NSManaged public var createdAt: Date?
    @NSManaged public var updatedAt: Date?
    @NSManaged public var confirmedBalance: Int64
    @NSManaged public var unconfirmedBalance: Int64
    @NSManaged public var immatureBalance: Int64
    @NSManaged public var metadata: Data?
}

@objc(TransactionEntity)
public class TransactionEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var walletId: UUID?
    @NSManaged public var txid: String?
    @NSManaged public var type: String?
    @NSManaged public var status: String?
    @NSManaged public var inputs: Data?
    @NSManaged public var outputs: Data?
    @NSManaged public var fee: Int64
    @NSManaged public var feeRate: Double
    @NSManaged public var memo: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var updatedAt: Date?
    @NSManaged public var broadcastAt: Date?
    @NSManaged public var confirmedAt: Date?
    @NSManaged public var blockHeight: Int32
    @NSManaged public var confirmations: Int32
    @NSManaged public var psbtData: Data?
    @NSManaged public var signatures: Data?
    @NSManaged public var metadata: Data?
}

@objc(AddressEntity)
public class AddressEntity: NSManagedObject {
    @NSManaged public var id: UUID?
    @NSManaged public var walletId: UUID?
    @NSManaged public var address: String?
    @NSManaged public var type: String?
    @NSManaged public var derivationPath: String?
    @NSManaged public var index: Int32
    @NSManaged public var isChange: Bool
    @NSManaged public var publicKey: String?
    @NSManaged public var redeemScript: Data?
    @NSManaged public var witnessScript: Data?
    @NSManaged public var label: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var usedAt: Date?
    @NSManaged public var confirmedBalance: Int64
    @NSManaged public var unconfirmedBalance: Int64
    @NSManaged public var transactionCount: Int32
    @NSManaged public var isUsed: Bool
}

// MARK: - Repository Errors

public enum RepositoryError: LocalizedError {
    case notFound
    case invalidData
    case encryptionKeyGenerationFailed
    case encryptionFailed
    case decryptionFailed

    public var errorDescription: String? {
        switch self {
        case .notFound:
            return "Entity not found"
        case .invalidData:
            return "Invalid data format"
        case .encryptionKeyGenerationFailed:
            return "Failed to generate encryption key"
        case .encryptionFailed:
            return "Failed to encrypt data"
        case .decryptionFailed:
            return "Failed to decrypt data"
        }
    }
}

// MARK: - Network Service Protocol

public protocol NetworkServiceProtocol {
    func fetchUTXOs(for addresses: [String]) async throws -> [UTXO]
    func broadcastTransaction(_ rawTx: Data) async throws -> String
    func getTransaction(txid: String) async throws -> Transaction?
    func getCurrentFeeRates() async throws -> FeeRates
}

public struct FeeRates {
    public let fast: Double      // ~10 minutes
    public let medium: Double     // ~30 minutes
    public let slow: Double       // ~1 hour
}