//
//  WalletView.swift
//  BitGuard
//
//  Main wallet interface with reactive UI patterns.
//

import SwiftUI
import Combine

public struct WalletView: View {

    @StateObject private var viewModel: WalletViewModel
    @State private var showingMenu = false
    @State private var selectedTab = 0

    public init(
        walletService: WalletServiceProtocol,
        networkService: NetworkServiceProtocol
    ) {
        self._viewModel = StateObject(wrappedValue: WalletViewModel(
            walletService: walletService,
            networkService: networkService
        ))
    }

    public var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                if viewModel.hasActiveWallet {
                    mainContent
                } else {
                    emptyState
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                toolbarContent
            }
            .sheet(isPresented: $viewModel.showingWalletSelector) {
                WalletSelectorView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showingCreateWallet) {
                CreateWalletView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showingSend) {
                SendTransactionView(viewModel: viewModel)
            }
            .sheet(isPresented: $viewModel.showingReceive) {
                ReceiveView(viewModel: viewModel)
            }
            .alert("Error", isPresented: $viewModel.showingError) {
                Button("OK") {
                    viewModel.error = nil
                }
            } message: {
                if let error = viewModel.error {
                    Text(error.localizedDescription)
                }
            }
            .refreshable {
                await viewModel.refreshWallets()
            }
        }
    }

    private var mainContent: some View {
        TabView(selection: $selectedTab) {
            OverviewTab(viewModel: viewModel)
                .tabItem {
                    Image(systemName: "bitcoinsign.circle")
                    Text("Balance")
                }
                .tag(0)

            TransactionsTab(viewModel: viewModel)
                .tabItem {
                    Image(systemName: "list.bullet")
                    Text("History")
                }
                .tag(1)

            SecurityTab(viewModel: viewModel)
                .tabItem {
                    Image(systemName: "lock.shield")
                    Text("Security")
                }
                .tag(2)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 24) {
            Image(systemName: "bitcoinsign.circle")
                .font(.system(size: 80))
                .foregroundColor(.secondary)

            VStack(spacing: 12) {
                Text("Welcome to BitGuard")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Create your first secure multisig wallet to get started")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button("Create Wallet") {
                viewModel.showingCreateWallet = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if viewModel.hasActiveWallet {
                Button {
                    viewModel.showingWalletSelector = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "wallet.pass")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(viewModel.activeWallet?.name ?? "No Wallet")
                                .font(.headline)
                                .lineLimit(1)

                            Text(viewModel.walletStatus)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            Menu {
                if viewModel.hasActiveWallet {
                    Button {
                        viewModel.showingSend = true
                    } label: {
                        Label("Send", systemImage: "arrow.up.circle")
                    }
                    .disabled(!viewModel.canSpend)

                    Button {
                        viewModel.showingReceive = true
                    } label: {
                        Label("Receive", systemImage: "arrow.down.circle")
                    }

                    Divider()
                }

                Button {
                    viewModel.showingCreateWallet = true
                } label: {
                    Label("New Wallet", systemImage: "plus.circle")
                }

                Button {
                    viewModel.showingSettings = true
                } label: {
                    Label("Settings", systemImage: "gear")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
    }
}

// MARK: - Overview Tab

private struct OverviewTab: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                balanceCard

                quickActions

                recentTransactions
            }
            .padding()
        }
    }

    private var balanceCard: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text("Total Balance")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Button {
                    viewModel.toggleCurrency()
                } label: {
                    HStack(spacing: 4) {
                        Text(viewModel.formattedBalance)
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)

                        Image(systemName: "arrow.2.squarepath")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }

            if !viewModel.pendingTransactions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "clock")
                            .foregroundColor(.orange)
                        Text("Pending Transactions")
                            .font(.headline)
                        Spacer()
                    }

                    ForEach(viewModel.pendingTransactions.prefix(3)) { transaction in
                        PendingTransactionRow(transaction: transaction)
                    }
                }
                .padding(.top, 8)
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    private var quickActions: some View {
        HStack(spacing: 16) {
            QuickActionButton(
                title: "Send",
                icon: "arrow.up.circle.fill",
                color: .red,
                enabled: viewModel.canSpend
            ) {
                viewModel.showingSend = true
            }

            QuickActionButton(
                title: "Receive",
                icon: "arrow.down.circle.fill",
                color: .green,
                enabled: true
            ) {
                viewModel.showingReceive = true
            }

            QuickActionButton(
                title: "Refresh",
                icon: "arrow.clockwise",
                color: .blue,
                enabled: !viewModel.isRefreshing
            ) {
                Task {
                    await viewModel.refreshBalance()
                }
            }
        }
    }

    private var recentTransactions: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Activity")
                    .font(.headline)
                Spacer()

                Button("View All") {
                    // Switch to transactions tab
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }

            if viewModel.recentTransactions.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tray")
                        .font(.title)
                        .foregroundColor(.secondary)

                    Text("No transactions yet")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(viewModel.recentTransactions.prefix(5)) { transaction in
                        TransactionRow(transaction: transaction)
                    }
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
}

// MARK: - Transactions Tab

private struct TransactionsTab: View {
    @ObservedObject var viewModel: WalletViewModel
    @State private var selectedFilter = TransactionFilter.all

    var body: some View {
        VStack(spacing: 0) {
            filterPicker

            transactionsList
        }
    }

    private var filterPicker: some View {
        Picker("Filter", selection: $selectedFilter) {
            ForEach(TransactionFilter.allCases, id: \.self) { filter in
                Text(filter.title)
                    .tag(filter)
            }
        }
        .pickerStyle(.segmented)
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    private var transactionsList: some View {
        List {
            ForEach(filteredTransactions) { transaction in
                TransactionRow(transaction: transaction)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
        }
        .listStyle(.plain)
        .refreshable {
            await viewModel.refreshWallets()
        }
    }

    private var filteredTransactions: [Transaction] {
        viewModel.recentTransactions.filter { transaction in
            selectedFilter.matches(transaction)
        }
    }
}

// MARK: - Security Tab

private struct SecurityTab: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        List {
            Section("Wallet Security") {
                SecurityStatusRow(
                    title: "Hardware Keys",
                    status: .active,
                    description: "Secure Enclave + Hardware Wallet"
                )

                SecurityStatusRow(
                    title: "Multi-Signature",
                    status: .active,
                    description: "\(viewModel.activeWallet?.multisigConfig.requiredSignatures ?? 0) of \(viewModel.activeWallet?.multisigConfig.totalCosigners ?? 0) signatures required"
                )

                SecurityStatusRow(
                    title: "Passkey Backup",
                    status: .active,
                    description: "Apple Passkey recovery enabled"
                )
            }

            Section("Recovery") {
                NavigationLink("Backup Wallet") {
                    BackupView(viewModel: viewModel)
                }

                NavigationLink("Test Recovery") {
                    RecoveryTestView(viewModel: viewModel)
                }
            }

            Section("Advanced") {
                NavigationLink("Signing Devices") {
                    SigningDevicesView(viewModel: viewModel)
                }

                NavigationLink("Transaction Policies") {
                    TransactionPoliciesView(viewModel: viewModel)
                }
            }
        }
    }
}

// MARK: - Supporting Views

private struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(enabled ? color : .secondary)

                Text(title)
                    .font(.caption)
                    .foregroundColor(enabled ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .opacity(enabled ? 1.0 : 0.6)
        }
        .disabled(!enabled)
    }
}

private struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 4) {
                Text(transaction.type.displayName)
                    .font(.headline)
                    .lineLimit(1)

                Text(transaction.id.uuidString.prefix(8))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(formatAmount(transaction.amount))
                    .font(.headline)
                    .foregroundColor(amountColor)

                Text(RelativeDateTimeFormatter().localizedString(for: transaction.createdAt, relativeTo: Date()))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        switch transaction.status {
        case .pending: return .orange
        case .confirmed: return .green
        case .failed: return .red
        case .cancelled: return .gray
        default: return .blue
        }
    }

    private var amountColor: Color {
        transaction.type == .received ? .green : .primary
    }

    private func formatAmount(_ satoshis: Satoshi) -> String {
        let btc = satoshis.btc
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 8
        let sign = transaction.type == .received ? "+" : "-"
        return "\(sign)₿\(formatter.string(from: btc as NSNumber) ?? "0.00")"
    }
}

private struct PendingTransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack {
            Image(systemName: "clock")
                .foregroundColor(.orange)

            Text("\(transaction.type.displayName) pending...")
                .font(.subheadline)

            Spacer()

            Text("₿\(transaction.amount.btc, specifier: "%.8f")")
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.vertical, 2)
    }
}

private struct SecurityStatusRow: View {
    let title: String
    let status: SecurityStatus
    let description: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: status.icon)
                .foregroundColor(status.color)
        }
    }
}

// MARK: - Helper Types

private enum TransactionFilter: CaseIterable {
    case all
    case sent
    case received
    case pending

    var title: String {
        switch self {
        case .all: return "All"
        case .sent: return "Sent"
        case .received: return "Received"
        case .pending: return "Pending"
        }
    }

    func matches(_ transaction: Transaction) -> Bool {
        switch self {
        case .all: return true
        case .sent: return transaction.type == .sent
        case .received: return transaction.type == .received
        case .pending: return transaction.status.isActive
        }
    }
}

private enum SecurityStatus {
    case active
    case warning
    case inactive

    var icon: String {
        switch self {
        case .active: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .inactive: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .active: return .green
        case .warning: return .orange
        case .inactive: return .red
        }
    }
}

// Placeholder views for navigation
private struct BackupView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Backup functionality coming soon")
            .navigationTitle("Backup Wallet")
    }
}

private struct RecoveryTestView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Recovery test functionality coming soon")
            .navigationTitle("Test Recovery")
    }
}

private struct SigningDevicesView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Signing devices management coming soon")
            .navigationTitle("Signing Devices")
    }
}

private struct TransactionPoliciesView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Transaction policies coming soon")
            .navigationTitle("Transaction Policies")
    }
}