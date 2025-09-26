//
//  NetworkService.swift
//  BitGuard
//
//  Network service for blockchain API integration.
//

import Foundation
import Combine
import Network

// MARK: - Network Service Protocol

public protocol NetworkServiceProtocol {
    func fetchBalance(for addresses: [String]) async throws -> [String: UInt64]
    func fetchTransactionHistory(for addresses: [String], limit: Int) async throws -> [NetworkTransaction]
    func fetchUnspentOutputs(for addresses: [String]) async throws -> [UTXO]
    func broadcastTransaction(_ rawTransaction: String) async throws -> String
    func estimateFee(priority: FeePriority) async throws -> Double
    func fetchBlockHeight() async throws -> Int
    func fetchTransaction(txid: String) async throws -> NetworkTransaction?
    func subscribe(to addresses: [String]) -> AnyPublisher<TransactionNotification, Never>
}

// MARK: - Network Service Implementation

public class NetworkService: NSObject, NetworkServiceProtocol {

    private let session: URLSession
    private let baseURL: URL
    private let apiKey: String?
    private let monitor: NWPathMonitor
    private var isConnected = true
    private var subscriptions = Set<AnyCancellable>()
    private var webSocketTask: URLSessionWebSocketTask?

    // Service endpoints
    private enum Endpoint {
        case balance(addresses: [String])
        case history(addresses: [String], limit: Int)
        case utxos(addresses: [String])
        case broadcast
        case feeEstimate
        case blockHeight
        case transaction(txid: String)

        func path(baseURL: URL) -> URL {
            switch self {
            case .balance:
                return baseURL.appendingPathComponent("/api/address/balance")
            case .history:
                return baseURL.appendingPathComponent("/api/address/history")
            case .utxos:
                return baseURL.appendingPathComponent("/api/address/utxos")
            case .broadcast:
                return baseURL.appendingPathComponent("/api/tx/broadcast")
            case .feeEstimate:
                return baseURL.appendingPathComponent("/api/fee/estimate")
            case .blockHeight:
                return baseURL.appendingPathComponent("/api/blocks/tip/height")
            case .transaction(let txid):
                return baseURL.appendingPathComponent("/api/tx/\(txid)")
            }
        }
    }

    public init(
        baseURL: URL = URL(string: "https://blockstream.info")!,
        apiKey: String? = nil
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.requestCachePolicy = .reloadIgnoringLocalCacheData

        if let apiKey = apiKey {
            config.httpAdditionalHeaders = [
                "Authorization": "Bearer \(apiKey)",
                "User-Agent": "BitGuard/1.0"
            ]
        }

        self.session = URLSession(configuration: config)
        self.monitor = NWPathMonitor()

        super.init()

        setupNetworkMonitoring()
    }

    deinit {
        monitor.cancel()
        webSocketTask?.cancel()
    }

    // MARK: - Network Monitoring

    private func setupNetworkMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isConnected = path.status == .satisfied
            }
        }

        let queue = DispatchQueue(label: "NetworkMonitor")
        monitor.start(queue: queue)
    }

    // MARK: - Balance Fetching

    public func fetchBalance(for addresses: [String]) async throws -> [String: UInt64] {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        guard !addresses.isEmpty else {
            return [:]
        }

        let url = Endpoint.balance(addresses: addresses).path(baseURL: baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody = AddressListRequest(addresses: addresses)
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        let balanceResponse = try JSONDecoder().decode(BalanceResponse.self, from: data)
        return balanceResponse.balances
    }

    // MARK: - Transaction History

    public func fetchTransactionHistory(for addresses: [String], limit: Int = 50) async throws -> [NetworkTransaction] {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        let url = Endpoint.history(addresses: addresses, limit: limit).path(baseURL: baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody = HistoryRequest(addresses: addresses, limit: limit)
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        let historyResponse = try JSONDecoder().decode(HistoryResponse.self, from: data)
        return historyResponse.transactions
    }

    // MARK: - UTXO Fetching

    public func fetchUnspentOutputs(for addresses: [String]) async throws -> [UTXO] {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        let url = Endpoint.utxos(addresses: addresses).path(baseURL: baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody = AddressListRequest(addresses: addresses)
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        let utxoResponse = try JSONDecoder().decode(UTXOResponse.self, from: data)
        return utxoResponse.utxos
    }

    // MARK: - Transaction Broadcasting

    public func broadcastTransaction(_ rawTransaction: String) async throws -> String {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        let url = Endpoint.broadcast.path(baseURL: baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody = BroadcastRequest(rawTransaction: rawTransaction)
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard 200...299 ~= httpResponse.statusCode else {
            let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data)
            throw NetworkError.broadcastFailed(errorResponse?.error ?? "Unknown error")
        }

        let broadcastResponse = try JSONDecoder().decode(BroadcastResponse.self, from: data)
        return broadcastResponse.txid
    }

    // MARK: - Fee Estimation

    public func estimateFee(priority: FeePriority) async throws -> Double {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        let url = Endpoint.feeEstimate.path(baseURL: baseURL)
        let request = URLRequest(url: url)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        let feeResponse = try JSONDecoder().decode(FeeEstimateResponse.self, from: data)

        switch priority {
        case .low:
            return feeResponse.economyFee
        case .normal:
            return feeResponse.normalFee
        case .high:
            return feeResponse.fastFee
        }
    }

    // MARK: - Block Height

    public func fetchBlockHeight() async throws -> Int {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        let url = Endpoint.blockHeight.path(baseURL: baseURL)
        let request = URLRequest(url: url)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        guard let heightString = String(data: data, encoding: .utf8),
              let height = Int(heightString.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw NetworkError.invalidResponse
        }

        return height
    }

    // MARK: - Transaction Details

    public func fetchTransaction(txid: String) async throws -> NetworkTransaction? {
        guard isConnected else {
            throw NetworkError.noConnection
        }

        let url = Endpoint.transaction(txid: txid).path(baseURL: baseURL)
        let request = URLRequest(url: url)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        if httpResponse.statusCode == 404 {
            return nil
        }

        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        return try JSONDecoder().decode(NetworkTransaction.self, from: data)
    }

    // MARK: - WebSocket Subscriptions

    public func subscribe(to addresses: [String]) -> AnyPublisher<TransactionNotification, Never> {
        let subject = PassthroughSubject<TransactionNotification, Never>()

        // Create WebSocket connection
        let wsURL = baseURL.absoluteString.replacingOccurrences(of: "https://", with: "wss://")
        guard let url = URL(string: "\(wsURL)/api/address/subscribe") else {
            return subject.eraseToAnyPublisher()
        }

        webSocketTask = session.webSocketTask(with: url)

        // Send subscription message
        let subscription = WebSocketSubscription(addresses: addresses)
        if let subscriptionData = try? JSONEncoder().encode(subscription) {
            let message = URLSessionWebSocketTask.Message.data(subscriptionData)
            webSocketTask?.send(message) { error in
                if let error = error {
                    print("WebSocket subscription error: \(error)")
                }
            }
        }

        // Listen for messages
        listenForWebSocketMessages(subject: subject)

        webSocketTask?.resume()

        return subject.eraseToAnyPublisher()
    }

    private func listenForWebSocketMessages(subject: PassthroughSubject<TransactionNotification, Never>) {
        webSocketTask?.receive { [weak self] result in
            switch result {
            case .success(let message):
                switch message {
                case .data(let data):
                    if let notification = try? JSONDecoder().decode(TransactionNotification.self, from: data) {
                        subject.send(notification)
                    }
                case .string(let text):
                    if let data = text.data(using: .utf8),
                       let notification = try? JSONDecoder().decode(TransactionNotification.self, from: data) {
                        subject.send(notification)
                    }
                @unknown default:
                    break
                }

                // Continue listening
                self?.listenForWebSocketMessages(subject: subject)

            case .failure(let error):
                print("WebSocket receive error: \(error)")
                // Attempt to reconnect after delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                    self?.listenForWebSocketMessages(subject: subject)
                }
            }
        }
    }
}

// MARK: - Request/Response Models

private struct AddressListRequest: Codable {
    let addresses: [String]
}

private struct HistoryRequest: Codable {
    let addresses: [String]
    let limit: Int
}

private struct BroadcastRequest: Codable {
    let rawTransaction: String
}

private struct WebSocketSubscription: Codable {
    let addresses: [String]
    let action: String = "subscribe"
}

private struct BalanceResponse: Codable {
    let balances: [String: UInt64]
}

private struct HistoryResponse: Codable {
    let transactions: [NetworkTransaction]
}

private struct UTXOResponse: Codable {
    let utxos: [UTXO]
}

private struct BroadcastResponse: Codable {
    let txid: String
}

private struct FeeEstimateResponse: Codable {
    let fastFee: Double
    let normalFee: Double
    let economyFee: Double
}

private struct ErrorResponse: Codable {
    let error: String
}

// MARK: - Network Models

public struct NetworkTransaction: Codable, Identifiable {
    public let id: String
    public let txid: String
    public let blockHeight: Int?
    public let blockTime: Date?
    public let confirmations: Int
    public let inputs: [TransactionInput]
    public let outputs: [TransactionOutput]
    public let fee: UInt64
    public let size: Int
    public let weight: Int

    public var isConfirmed: Bool {
        confirmations > 0
    }
}

public struct TransactionInput: Codable {
    public let txid: String
    public let vout: Int
    public let scriptSig: String
    public let witness: [String]?
    public let sequence: UInt32
    public let address: String?
    public let value: UInt64?
}

public struct TransactionOutput: Codable {
    public let value: UInt64
    public let n: Int
    public let scriptPubKey: String
    public let address: String?
    public let spent: Bool
}

public struct UTXO: Codable, Identifiable {
    public let id = UUID()
    public let txid: String
    public let vout: Int
    public let value: UInt64
    public let address: String
    public let scriptPubKey: String
    public let confirmations: Int
    public let blockHeight: Int?

    private enum CodingKeys: String, CodingKey {
        case txid, vout, value, address, scriptPubKey, confirmations, blockHeight
    }
}

public struct TransactionNotification: Codable {
    public let address: String
    public let txid: String
    public let type: NotificationType
    public let confirmations: Int

    public enum NotificationType: String, Codable {
        case incoming = "incoming"
        case outgoing = "outgoing"
        case confirmation = "confirmation"
    }
}

// MARK: - Supporting Types

public enum FeePriority {
    case low
    case normal
    case high
}

// MARK: - Network Errors

public enum NetworkError: LocalizedError {
    case noConnection
    case invalidResponse
    case serverError(Int)
    case broadcastFailed(String)
    case timeout
    case invalidURL

    public var errorDescription: String? {
        switch self {
        case .noConnection:
            return "No internet connection"
        case .invalidResponse:
            return "Invalid server response"
        case .serverError(let code):
            return "Server error: \(code)"
        case .broadcastFailed(let message):
            return "Transaction broadcast failed: \(message)"
        case .timeout:
            return "Request timed out"
        case .invalidURL:
            return "Invalid URL"
        }
    }
}