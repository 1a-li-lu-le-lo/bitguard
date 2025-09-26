//
//  Balance.swift
//  BitGuard
//
//  Bitcoin wallet balance representation.
//

import Foundation

// MARK: - Balance

public struct Balance: Codable, Equatable {

    // MARK: - Properties

    public let total: Satoshi
    public let available: Satoshi
    public let pending: Satoshi
    public let confirmed: Satoshi
    public let unconfirmed: Satoshi
    public let immature: Satoshi
    public let lastUpdated: Date

    // MARK: - Initialization

    public init(
        total: Satoshi,
        available: Satoshi,
        pending: Satoshi,
        confirmed: Satoshi = Satoshi(satoshis: 0),
        unconfirmed: Satoshi = Satoshi(satoshis: 0),
        immature: Satoshi = Satoshi(satoshis: 0),
        lastUpdated: Date = Date()
    ) {
        self.total = total
        self.available = available
        self.pending = pending
        self.confirmed = confirmed
        self.unconfirmed = unconfirmed
        self.immature = immature
        self.lastUpdated = lastUpdated
    }

    // Convenience initializer for common use cases
    public init(
        confirmed: UInt64,
        unconfirmed: UInt64,
        immature: UInt64
    ) {
        let confirmedSats = Satoshi(satoshis: confirmed)
        let unconfirmedSats = Satoshi(satoshis: unconfirmed)
        let immatureSats = Satoshi(satoshis: immature)

        self.confirmed = confirmedSats
        self.unconfirmed = unconfirmedSats
        self.immature = immatureSats
        self.total = Satoshi(satoshis: confirmed + unconfirmed + immature)
        self.available = confirmedSats
        self.pending = unconfirmedSats
        self.lastUpdated = Date()
    }

    // MARK: - Computed Properties

    /// Total spendable balance (confirmed only)
    public var spendable: Satoshi {
        return confirmed
    }

    /// Whether the balance is stale (last updated more than 5 minutes ago)
    public var isStale: Bool {
        return Date().timeIntervalSince(lastUpdated) > 300 // 5 minutes
    }

    /// Whether there are any pending transactions
    public var hasPendingTransactions: Bool {
        return pending.satoshis > 0 || unconfirmed.satoshis > 0
    }
}

// MARK: - Display Helpers

extension Balance {

    /// Formatted display string for total balance
    public var displayString: String {
        return total.displayString
    }

    /// Formatted display string for available balance
    public var availableDisplayString: String {
        return available.displayString
    }

    /// Status description for UI display
    public var statusDescription: String {
        if hasPendingTransactions {
            return "Syncing..."
        } else if isStale {
            return "Needs refresh"
        } else {
            return "Up to date"
        }
    }
}

// MARK: - Satoshi

public struct Satoshi: Codable, Equatable, Comparable {

    // MARK: - Properties

    public let satoshis: UInt64

    // MARK: - Initialization

    public init(satoshis: UInt64) {
        self.satoshis = satoshis
    }

    public init(btc: Double) {
        self.satoshis = UInt64(btc * 100_000_000)
    }

    // MARK: - Computed Properties

    /// Value in Bitcoin (BTC)
    public var btc: Double {
        return Double(satoshis) / 100_000_000.0
    }

    /// Formatted display string
    public var displayString: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 8
        formatter.minimumFractionDigits = 0

        let btcValue = btc
        if let formatted = formatter.string(from: NSNumber(value: btcValue)) {
            return "\(formatted) BTC"
        }
        return "0 BTC"
    }

    /// Short display string for compact views
    public var shortDisplayString: String {
        if satoshis >= 100_000_000 {
            // Display in BTC for amounts >= 1 BTC
            return String(format: "%.4f BTC", btc)
        } else if satoshis >= 100_000 {
            // Display in mBTC for amounts >= 0.001 BTC
            return String(format: "%.1f mBTC", btc * 1000)
        } else {
            // Display in sats for small amounts
            return "\(satoshis) sats"
        }
    }

    // MARK: - Arithmetic Operations

    public static func + (lhs: Satoshi, rhs: Satoshi) -> Satoshi {
        return Satoshi(satoshis: lhs.satoshis + rhs.satoshis)
    }

    public static func - (lhs: Satoshi, rhs: Satoshi) -> Satoshi {
        return Satoshi(satoshis: lhs.satoshis - rhs.satoshis)
    }

    public static func * (lhs: Satoshi, rhs: Double) -> Satoshi {
        return Satoshi(satoshis: UInt64(Double(lhs.satoshis) * rhs))
    }

    // MARK: - Comparable

    public static func < (lhs: Satoshi, rhs: Satoshi) -> Bool {
        return lhs.satoshis < rhs.satoshis
    }

    public static func <= (lhs: Satoshi, rhs: Satoshi) -> Bool {
        return lhs.satoshis <= rhs.satoshis
    }

    public static func > (lhs: Satoshi, rhs: Satoshi) -> Bool {
        return lhs.satoshis > rhs.satoshis
    }

    public static func >= (lhs: Satoshi, rhs: Satoshi) -> Bool {
        return lhs.satoshis >= rhs.satoshis
    }
}

// MARK: - Constants

extension Satoshi {
    public static let zero = Satoshi(satoshis: 0)
    public static let dustLimit = Satoshi(satoshis: 546)
    public static let oneBTC = Satoshi(satoshis: 100_000_000)
}