//
//  ElectrumClient.swift
//  BitGuard
//
//  Electrum protocol client for Bitcoin network access.
//

import Foundation
import Network
import Combine

// MARK: - Electrum Client Protocol

public protocol ElectrumClientProtocol {
    func connect() async throws
    func disconnect()
    func getBalance(for scriptHash: String) async throws -> ElectrumBalance
    func getHistory(for scriptHash: String) async throws -> [ElectrumHistoryItem]
    func getUnspentOutputs(for scriptHash: String) async throws -> [ElectrumUTXO]
    func broadcastTransaction(_ rawTx: String) async throws -> String
    func estimateFee(blocks: Int) async throws -> Double
    func getBlockHeader(height: Int) async throws -> ElectrumBlockHeader
    func subscribeToAddress(_ scriptHash: String) -> AnyPublisher<ElectrumNotification, Never>
}

// MARK: - Electrum Client Implementation

public class ElectrumClient: ElectrumClientProtocol {

    private let host: String
    private let port: Int
    private let useSSL: Bool
    private var connection: NWConnection?
    private var isConnected = false
    private var requestId: Int = 1
    private var pendingRequests: [Int: CheckedContinuation<Data, Error>] = [:]
    private var subscriptions: [String: PassthroughSubject<ElectrumNotification, Never>] = [:]

    private let queue = DispatchQueue(label: "ElectrumClient", qos: .default)
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()

    public init(
        host: String = "electrum.blockstream.info",
        port: Int = 50002,
        useSSL: Bool = true
    ) {
        self.host = host
        self.port = port
        self.useSSL = useSSL
    }

    deinit {
        disconnect()
    }

    // MARK: - Connection Management

    public func connect() async throws {
        guard !isConnected else { return }

        let endpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(integerLiteral: UInt16(port))
        )

        let parameters: NWParameters
        if useSSL {
            parameters = NWParameters(tls: .init())
        } else {
            parameters = NWParameters.tcp
        }

        connection = NWConnection(to: endpoint, using: parameters)

        return try await withCheckedThrowingContinuation { continuation in
            connection?.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    self?.isConnected = true
                    self?.startReceiving()
                    continuation.resume()
                case .failed(let error):
                    continuation.resume(throwing: ElectrumError.connectionFailed(error.localizedDescription))
                case .cancelled:
                    continuation.resume(throwing: ElectrumError.connectionCancelled)
                default:
                    break
                }
            }

            connection?.start(queue: queue)
        }
    }

    public func disconnect() {
        connection?.cancel()
        connection = nil
        isConnected = false
        pendingRequests.removeAll()
        subscriptions.removeAll()
    }

    // MARK: - Message Handling

    private func startReceiving() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            if let error = error {
                print("Electrum receive error: \(error)")
                return
            }

            if let data = data, !data.isEmpty {
                self?.handleReceivedData(data)
            }

            if !isComplete {
                self?.startReceiving()
            }
        }
    }

    private func handleReceivedData(_ data: Data) {
        // Split data by newlines (Electrum protocol uses line-based JSON)
        let string = String(data: data, encoding: .utf8) ?? ""
        let lines = string.components(separatedBy: .newlines).filter { !$0.isEmpty }

        for line in lines {
            guard let lineData = line.data(using: .utf8) else { continue }

            if let response = try? jsonDecoder.decode(ElectrumResponse.self, from: lineData) {
                handleResponse(response)
            } else if let notification = try? jsonDecoder.decode(ElectrumNotification.self, from: lineData) {
                handleNotification(notification)
            }
        }
    }

    private func handleResponse(_ response: ElectrumResponse) {
        guard let continuation = pendingRequests.removeValue(forKey: response.id) else {
            return
        }

        if let error = response.error {
            continuation.resume(throwing: ElectrumError.serverError(error.message))
        } else if let result = response.result {
            continuation.resume(returning: result)
        } else {
            continuation.resume(throwing: ElectrumError.invalidResponse)
        }
    }

    private func handleNotification(_ notification: ElectrumNotification) {
        // Handle subscription notifications
        for (_, subject) in subscriptions {
            subject.send(notification)
        }
    }

    // MARK: - Request Sending

    private func sendRequest<T: Codable>(
        method: String,
        params: [Any] = []
    ) async throws -> T {
        guard isConnected else {
            throw ElectrumError.notConnected
        }

        let id = requestId
        requestId += 1

        let request = ElectrumRequest(
            id: id,
            method: method,
            params: params
        )

        let requestData = try jsonEncoder.encode(request)
        var messageData = requestData
        messageData.append("\n".data(using: .utf8)!)

        // Send the request
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection?.send(content: messageData, completion: .contentProcessed { error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            })
        }

        // Wait for response
        return try await withCheckedThrowingContinuation { continuation in
            pendingRequests[id] = continuation
        }
    }

    // MARK: - Protocol Methods

    public func getBalance(for scriptHash: String) async throws -> ElectrumBalance {
        let response: ElectrumBalanceResponse = try await sendRequest(
            method: "blockchain.scripthash.get_balance",
            params: [scriptHash]
        )

        return ElectrumBalance(
            confirmed: response.confirmed,
            unconfirmed: response.unconfirmed
        )
    }

    public func getHistory(for scriptHash: String) async throws -> [ElectrumHistoryItem] {
        return try await sendRequest(
            method: "blockchain.scripthash.get_history",
            params: [scriptHash]
        )
    }

    public func getUnspentOutputs(for scriptHash: String) async throws -> [ElectrumUTXO] {
        return try await sendRequest(
            method: "blockchain.scripthash.listunspent",
            params: [scriptHash]
        )
    }

    public func broadcastTransaction(_ rawTx: String) async throws -> String {
        return try await sendRequest(
            method: "blockchain.transaction.broadcast",
            params: [rawTx]
        )
    }

    public func estimateFee(blocks: Int) async throws -> Double {
        let feeRate: Double = try await sendRequest(
            method: "blockchain.estimatefee",
            params: [blocks]
        )

        // Convert from BTC/kB to sats/vB
        return feeRate > 0 ? (feeRate * 100_000_000) / 1000 : 1.0
    }

    public func getBlockHeader(height: Int) async throws -> ElectrumBlockHeader {
        return try await sendRequest(
            method: "blockchain.block.header",
            params: [height]
        )
    }

    public func subscribeToAddress(_ scriptHash: String) -> AnyPublisher<ElectrumNotification, Never> {
        let subject = PassthroughSubject<ElectrumNotification, Never>()
        subscriptions[scriptHash] = subject

        // Send subscription request
        Task {
            do {
                let _: String? = try await sendRequest(
                    method: "blockchain.scripthash.subscribe",
                    params: [scriptHash]
                )
            } catch {
                print("Subscription failed: \(error)")
            }
        }

        return subject.eraseToAnyPublisher()
    }

    // MARK: - Utility Methods

    public static func scriptHashFromAddress(_ address: String) -> String? {
        // Convert Bitcoin address to script hash (SHA256 of script, reversed)
        // This is a simplified implementation
        guard let decoded = decodeBase58Check(address) else { return nil }

        // For P2PKH addresses
        if decoded.first == 0x00 || decoded.first == 0x6f {  // Mainnet/Testnet
            let pubkeyHash = decoded.dropFirst().dropLast(4)  // Remove version and checksum
            var script = Data([0x76, 0xa9, 0x14])  // OP_DUP OP_HASH160 OP_PUSHDATA(20)
            script.append(pubkeyHash)
            script.append(contentsOf: [0x88, 0xac])  // OP_EQUALVERIFY OP_CHECKSIG

            return script.sha256.reversed().hexString
        }

        // For other address types, would need proper implementation
        return nil
    }

    private static func decodeBase58Check(_ string: String) -> Data? {
        // Simplified Base58 decode - would need proper implementation
        return nil
    }
}

// MARK: - Electrum Models

public struct ElectrumRequest: Codable {
    let id: Int
    let method: String
    let params: [Any]

    enum CodingKeys: CodingKey {
        case id, method, params
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(method, forKey: .method)

        // Encode params as JSON array
        let jsonData = try JSONSerialization.data(withJSONObject: params)
        let jsonString = String(data: jsonData, encoding: .utf8)!
        let jsonArray = try JSONDecoder().decode([AnyCodable].self, from: jsonData)
        try container.encode(jsonArray, forKey: .params)
    }
}

public struct ElectrumResponse: Codable {
    let id: Int
    let result: Data?
    let error: ElectrumError.ServerError?

    enum CodingKeys: String, CodingKey {
        case id, result, error
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)

        // Try to decode result as raw JSON data
        if container.contains(.result) {
            let resultValue = try container.decode(AnyCodable.self, forKey: .result)
            result = try JSONEncoder().encode(resultValue)
        } else {
            result = nil
        }

        error = try container.decodeIfPresent(ElectrumError.ServerError.self, forKey: .error)
    }
}

public struct ElectrumNotification: Codable {
    let method: String
    let params: [AnyCodable]
}

public struct ElectrumBalance: Codable {
    public let confirmed: UInt64
    public let unconfirmed: UInt64

    public var total: UInt64 {
        confirmed + unconfirmed
    }
}

private struct ElectrumBalanceResponse: Codable {
    let confirmed: UInt64
    let unconfirmed: UInt64
}

public struct ElectrumHistoryItem: Codable {
    public let txHash: String
    public let height: Int
    public let fee: UInt64?

    enum CodingKeys: String, CodingKey {
        case txHash = "tx_hash"
        case height
        case fee
    }
}

public struct ElectrumUTXO: Codable {
    public let txHash: String
    public let txPos: Int
    public let value: UInt64
    public let height: Int

    enum CodingKeys: String, CodingKey {
        case txHash = "tx_hash"
        case txPos = "tx_pos"
        case value
        case height
    }
}

public struct ElectrumBlockHeader: Codable {
    public let version: Int
    public let prevBlockHash: String
    public let merkleRoot: String
    public let timestamp: Int
    public let bits: Int
    public let nonce: Int
    public let blockHash: String

    enum CodingKeys: String, CodingKey {
        case version
        case prevBlockHash = "prev_block_hash"
        case merkleRoot = "merkle_root"
        case timestamp
        case bits
        case nonce
        case blockHash = "block_hash"
    }
}

// MARK: - Helper Types

private struct AnyCodable: Codable {
    let value: Any

    init<T>(_ value: T?) {
        self.value = value ?? ()
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()

        switch value {
        case is NSNull:
            try container.encodeNil()
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        case let dictionary as [String: Any]:
            try container.encode(dictionary.mapValues { AnyCodable($0) })
        default:
            let context = EncodingError.Context(codingPath: container.codingPath, debugDescription: "AnyCodable value cannot be encoded")
            throw EncodingError.invalidValue(value, context)
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            value = NSNull()
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else if let dictionary = try? container.decode([String: AnyCodable].self) {
            value = dictionary.mapValues { $0.value }
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "AnyCodable value cannot be decoded"))
        }
    }
}

// MARK: - Electrum Errors

public enum ElectrumError: LocalizedError {
    case notConnected
    case connectionFailed(String)
    case connectionCancelled
    case serverError(String)
    case invalidResponse
    case timeout

    public var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Not connected to Electrum server"
        case .connectionFailed(let message):
            return "Connection failed: \(message)"
        case .connectionCancelled:
            return "Connection was cancelled"
        case .serverError(let message):
            return "Server error: \(message)"
        case .invalidResponse:
            return "Invalid response from server"
        case .timeout:
            return "Request timed out"
        }
    }

    struct ServerError: Codable {
        let code: Int
        let message: String
    }
}

// MARK: - Extensions

extension Data {
    var sha256: Data {
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        self.withUnsafeBytes {
            _ = CC_SHA256($0.baseAddress, CC_LONG(self.count), &hash)
        }
        return Data(hash)
    }

    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}

// C function declaration for SHA256
import CommonCrypto

private func CC_SHA256(_ data: UnsafeRawPointer?, _ len: CC_LONG, _ md: UnsafeMutablePointer<UInt8>?) -> UnsafeMutablePointer<UInt8>? {
    return CommonCrypto.CC_SHA256(data, len, md)
}