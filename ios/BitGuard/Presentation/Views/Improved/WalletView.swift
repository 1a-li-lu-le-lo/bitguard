//
//  WalletView.swift (HIG-Improved)
//  BitGuard
//
//  Apple HIG-compliant wallet interface with enhanced UX patterns.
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
                // Use semantic background color
                BitGuardColors.backgroundGrouped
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
                        .font(BitGuardTypography.body)
                }
            }
            .refreshable {
                await viewModel.refreshWallets()
            }
        }
    }

    // MARK: - Main Content

    private var mainContent: some View {
        TabView(selection: $selectedTab) {
            OverviewTab(viewModel: viewModel)
                .tabItem {
                    Label("Balance", systemImage: BitGuardSymbols.bitcoinFill)
                }
                .tag(0)

            TransactionsTab(viewModel: viewModel)
                .tabItem {
                    Label("History", systemImage: "list.bullet")
                }
                .tag(1)

            SecurityTab(viewModel: viewModel)
                .tabItem {
                    Label("Security", systemImage: BitGuardSymbols.securityFill)
                }
                .tag(2)
        }
        .accentColor(BitGuardColors.primaryBlue)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: BitGuardSpacing.sectionLarge) {
            // Hero illustration
            VStack(spacing: BitGuardSpacing.xl) {
                Image(systemName: BitGuardSymbols.shieldFill)
                    .font(.system(size: 80, weight: .light))
                    .foregroundColor(BitGuardColors.primaryBlue)
                    .symbolRenderingMode(.hierarchical)

                VStack(spacing: BitGuardSpacing.md) {
                    Text("Welcome to BitGuard")
                        .font(BitGuardTypography.largeTitle)
                        .foregroundColor(BitGuardColors.labelPrimary)
                        .multilineTextAlignment(.center)

                    Text("Create your first secure multisig wallet to get started")
                        .font(BitGuardTypography.body)
                        .foregroundColor(BitGuardColors.labelSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BitGuardSpacing.xl)
                }
            }

            // Call to action
            Button("Create Wallet") {
                viewModel.showingCreateWallet = true
            }
            .buttonStyle(BitGuardComponentStyles.PrimaryButton())
            .padding(.horizontal, BitGuardSpacing.screenPadding)
        }
        .padding(BitGuardSpacing.screenPadding)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if viewModel.hasActiveWallet {
                walletSelector
            }
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            menuButton
        }
    }

    private var walletSelector: some View {
        Button {
            viewModel.showingWalletSelector = true
        } label: {
            HStack(spacing: BitGuardSpacing.xs) {
                Image(systemName: BitGuardSymbols.walletFill)
                    .font(BitGuardTypography.headline)
                    .foregroundColor(BitGuardColors.primaryBlue)

                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.activeWallet?.name ?? "No Wallet")
                        .font(BitGuardTypography.headline)
                        .foregroundColor(BitGuardColors.labelPrimary)
                        .lineLimit(1)

                    Text(viewModel.walletStatus)
                        .font(BitGuardTypography.caption1)
                        .foregroundColor(BitGuardColors.labelSecondary)
                }

                Image(systemName: BitGuardSymbols.down)
                    .font(BitGuardTypography.caption1)
                    .foregroundColor(BitGuardColors.labelTertiary)
            }
        }
        .accessibilityLabel("Switch wallet")
        .accessibilityHint("Tap to select a different wallet")
    }

    private var menuButton: some View {
        Menu {
            if viewModel.hasActiveWallet {
                Button {
                    viewModel.showingSend = true
                } label: {
                    Label("Send", systemImage: BitGuardSymbols.sendFill)
                }
                .disabled(!viewModel.canSpend)

                Button {
                    viewModel.showingReceive = true
                } label: {
                    Label("Receive", systemImage: BitGuardSymbols.receiveFill)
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
                Label("Settings", systemImage: BitGuardSymbols.settings)
            }
        } label: {
            Image(systemName: BitGuardSymbols.menu)
                .font(BitGuardTypography.headline)
                .foregroundColor(BitGuardColors.primaryBlue)
        }
        .accessibilityLabel("More options")
    }
}

// MARK: - Overview Tab

private struct OverviewTab: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: BitGuardSpacing.lg) {
                balanceCard
                quickActions
                recentTransactions
            }
            .screenPadding()
            .padding(.vertical, BitGuardSpacing.lg)
        }
        .background(BitGuardColors.backgroundGrouped)
    }

    // MARK: - Balance Card

    private var balanceCard: some View {
        VStack(spacing: BitGuardSpacing.xl) {
            // Main balance display
            VStack(spacing: BitGuardSpacing.sm) {
                Text("Total Balance")
                    .font(BitGuardTypography.subheadline)
                    .foregroundColor(BitGuardColors.labelSecondary)

                Button {
                    viewModel.toggleCurrency()
                } label: {
                    HStack(spacing: BitGuardSpacing.xs) {
                        Text(viewModel.formattedBalance)
                            .font(BitGuardTypography.financialLarge)
                            .foregroundColor(BitGuardColors.labelPrimary)

                        Image(systemName: BitGuardSymbols.exchange)
                            .font(BitGuardTypography.caption1)
                            .foregroundColor(BitGuardColors.labelTertiary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Balance: \(viewModel.formattedBalance)")
                .accessibilityHint("Tap to switch currency")
            }

            // Pending transactions alert
            if !viewModel.pendingTransactions.isEmpty {
                pendingTransactionsAlert
            }

            // Balance breakdown (if needed)
            if viewModel.totalBalance.available != viewModel.totalBalance.total {
                balanceBreakdown
            }
        }
        .containerPadding()
        .standardCard()
    }

    private var pendingTransactionsAlert: some View {
        VStack(alignment: .leading, spacing: BitGuardSpacing.sm) {
            HStack(spacing: BitGuardSpacing.sm) {
                Image(systemName: BitGuardSymbols.pending)
                    .foregroundColor(BitGuardColors.statusPending)
                    .font(BitGuardTypography.headline)

                Text("Pending Transactions")
                    .font(BitGuardTypography.headline)
                    .foregroundColor(BitGuardColors.labelPrimary)

                Spacer()
            }

            ForEach(viewModel.pendingTransactions.prefix(3)) { transaction in
                PendingTransactionRow(transaction: transaction)
            }
        }
        .padding(BitGuardSpacing.md)
        .background(BitGuardColors.statusPending.opacity(0.1))
        .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
    }

    private var balanceBreakdown: some View {
        VStack(spacing: BitGuardSpacing.xs) {
            Divider()
                .background(BitGuardColors.separator)

            HStack {
                Text("Available")
                    .font(BitGuardTypography.footnote)
                    .foregroundColor(BitGuardColors.labelSecondary)

                Spacer()

                Text("₿\(viewModel.totalBalance.available.btc, specifier: "%.8f")")
                    .font(BitGuardTypography.financialSmall)
                    .foregroundColor(BitGuardColors.labelPrimary)
            }

            if viewModel.totalBalance.pending > 0 {
                HStack {
                    Text("Pending")
                        .font(BitGuardTypography.footnote)
                        .foregroundColor(BitGuardColors.labelSecondary)

                    Spacer()

                    Text("₿\(viewModel.totalBalance.pending.btc, specifier: "%.8f")")
                        .font(BitGuardTypography.financialSmall)
                        .foregroundColor(BitGuardColors.statusPending)
                }
            }
        }
    }

    // MARK: - Quick Actions

    private var quickActions: some View {
        HStack(spacing: BitGuardSpacing.md) {
            QuickActionButton(
                title: "Send",
                symbol: BitGuardSymbols.sendFill,
                color: BitGuardColors.statusError,
                enabled: viewModel.canSpend
            ) {
                viewModel.showingSend = true
            }

            QuickActionButton(
                title: "Receive",
                symbol: BitGuardSymbols.receiveFill,
                color: BitGuardColors.successGreen,
                enabled: true
            ) {
                viewModel.showingReceive = true
            }

            QuickActionButton(
                title: "Refresh",
                symbol: BitGuardSymbols.sync,
                color: BitGuardColors.primaryBlue,
                enabled: !viewModel.isRefreshing
            ) {
                Task {
                    await viewModel.refreshBalance()
                }
            }
        }
    }

    // MARK: - Recent Transactions

    private var recentTransactions: some View {
        VStack(alignment: .leading, spacing: BitGuardSpacing.lg) {
            HStack {
                Text("Recent Activity")
                    .font(BitGuardTypography.title3)
                    .foregroundColor(BitGuardColors.labelPrimary)

                Spacer()

                Button("View All") {
                    // Switch to transactions tab
                }
                .font(BitGuardTypography.subheadline)
                .foregroundColor(BitGuardColors.primaryBlue)
            }

            if viewModel.recentTransactions.isEmpty {
                emptyTransactionsState
            } else {
                LazyVStack(spacing: BitGuardSpacing.sm) {
                    ForEach(viewModel.recentTransactions.prefix(5)) { transaction in
                        TransactionRow(transaction: transaction)
                            .background(BitGuardColors.backgroundPrimary)
                    }
                }
            }
        }
        .containerPadding()
        .standardCard()
    }

    private var emptyTransactionsState: some View {
        VStack(spacing: BitGuardSpacing.md) {
            Image(systemName: "tray")
                .font(.system(size: 32))
                .foregroundColor(BitGuardColors.labelTertiary)
                .symbolRenderingMode(.hierarchical)

            Text("No transactions yet")
                .font(BitGuardTypography.body)
                .foregroundColor(BitGuardColors.labelSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, BitGuardSpacing.sectionLarge)
    }
}

// MARK: - Quick Action Button

private struct QuickActionButton: View {
    let title: String
    let symbol: String
    let color: Color
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: BitGuardSpacing.sm) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(enabled ? color : BitGuardColors.labelQuaternary)
                    .symbolRenderingMode(.hierarchical)

                Text(title)
                    .font(BitGuardTypography.caption1)
                    .fontWeight(.medium)
                    .foregroundColor(enabled ? BitGuardColors.labelPrimary : BitGuardColors.labelTertiary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: BitGuardSpacing.cellHeight)
            .background(BitGuardColors.backgroundSecondary)
            .cornerRadius(BitGuardSpacing.cornerRadius)
            .opacity(enabled ? 1.0 : 0.6)
        }
        .disabled(!enabled)
        .accessibilityLabel(title)
        .accessibilityHint(enabled ? "Tap to \(title.lowercased())" : "Not available")
    }
}

// MARK: - Transaction Row

private struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: BitGuardSpacing.md) {
            // Status indicator
            Image(systemName: statusSymbol)
                .font(BitGuardTypography.headline)
                .foregroundColor(statusColor)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 24)

            // Transaction details
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.type.displayName)
                    .font(BitGuardTypography.headline)
                    .foregroundColor(BitGuardColors.labelPrimary)
                    .lineLimit(1)

                Text(transaction.id.uuidString.prefix(8))
                    .font(BitGuardTypography.caption1)
                    .foregroundColor(BitGuardColors.labelTertiary)
                    .fontDesign(.monospaced)
            }

            Spacer()

            // Amount and time
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatAmount(transaction.amount))
                    .font(BitGuardTypography.financialMedium)
                    .foregroundColor(amountColor)

                Text(RelativeDateTimeFormatter().localizedString(for: transaction.createdAt, relativeTo: Date()))
                    .font(BitGuardTypography.caption1)
                    .foregroundColor(BitGuardColors.labelSecondary)
            }
        }
        .padding(.vertical, BitGuardSpacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(transaction.type.displayName), \(formatAmount(transaction.amount)), \(transaction.status)")
    }

    private var statusSymbol: String {
        switch transaction.status {
        case .pending: return BitGuardSymbols.pending
        case .confirmed: return BitGuardSymbols.success
        case .failed: return BitGuardSymbols.error
        case .cancelled: return "xmark.circle"
        default: return "circle"
        }
    }

    private var statusColor: Color {
        switch transaction.status {
        case .pending: return BitGuardColors.statusPending
        case .confirmed: return BitGuardColors.statusSecure
        case .failed: return BitGuardColors.statusError
        case .cancelled: return BitGuardColors.statusInactive
        default: return BitGuardColors.labelSecondary
        }
    }

    private var amountColor: Color {
        transaction.type == .received ? BitGuardColors.amountPositive : BitGuardColors.labelPrimary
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

// MARK: - Pending Transaction Row

private struct PendingTransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: BitGuardSpacing.sm) {
            Image(systemName: BitGuardSymbols.pending)
                .foregroundColor(BitGuardColors.statusPending)
                .font(BitGuardTypography.footnote)

            Text("\(transaction.type.displayName) pending...")
                .font(BitGuardTypography.footnote)
                .foregroundColor(BitGuardColors.labelSecondary)

            Spacer()

            Text("₿\(transaction.amount.btc, specifier: "%.8f")")
                .font(BitGuardTypography.financialTiny)
                .foregroundColor(BitGuardColors.labelPrimary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Transactions Tab

private struct TransactionsTab: View {
    @ObservedObject var viewModel: WalletViewModel
    @State private var selectedFilter = TransactionFilter.all

    var body: some View {
        VStack(spacing: 0) {
            // Filter picker
            filterPicker

            // Transactions list
            transactionsList
        }
        .background(BitGuardColors.backgroundGrouped)
    }

    private var filterPicker: some View {
        Picker("Filter", selection: $selectedFilter) {
            ForEach(TransactionFilter.allCases, id: \.self) { filter in
                Text(filter.title)
                    .tag(filter)
            }
        }
        .pickerStyle(.segmented)
        .padding(BitGuardSpacing.lg)
        .background(BitGuardColors.backgroundGrouped)
    }

    private var transactionsList: some View {
        List {
            ForEach(filteredTransactions) { transaction in
                TransactionRow(transaction: transaction)
                    .listRowInsets(EdgeInsets(
                        top: BitGuardSpacing.sm,
                        leading: BitGuardSpacing.lg,
                        bottom: BitGuardSpacing.sm,
                        trailing: BitGuardSpacing.lg
                    ))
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
                    description: "Secure Enclave + Hardware Wallet",
                    symbol: BitGuardSymbols.keyFill
                )

                SecurityStatusRow(
                    title: "Multi-Signature",
                    status: .active,
                    description: "\(viewModel.activeWallet?.multisigConfig.requiredSignatures ?? 0) of \(viewModel.activeWallet?.multisigConfig.totalCosigners ?? 0) signatures required",
                    symbol: "person.2.badge.key.fill"
                )

                SecurityStatusRow(
                    title: "Passkey Backup",
                    status: .active,
                    description: "Apple Passkey recovery enabled",
                    symbol: BitGuardSymbols.faceID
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
        .background(BitGuardColors.backgroundGrouped)
    }
}

// MARK: - Security Status Row

private struct SecurityStatusRow: View {
    let title: String
    let status: SecurityStatus
    let description: String
    let symbol: String

    var body: some View {
        HStack(spacing: BitGuardSpacing.md) {
            Image(systemName: symbol)
                .font(BitGuardTypography.title3)
                .foregroundColor(BitGuardColors.primaryBlue)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(BitGuardTypography.headline)
                    .foregroundColor(BitGuardColors.labelPrimary)

                Text(description)
                    .font(BitGuardTypography.caption1)
                    .foregroundColor(BitGuardColors.labelSecondary)
            }

            Spacer()

            Image(systemName: status.icon)
                .foregroundColor(status.color)
                .font(BitGuardTypography.headline)
        }
        .padding(.vertical, BitGuardSpacing.xs)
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
        case .active: return BitGuardSymbols.success
        case .warning: return BitGuardSymbols.warning
        case .inactive: return BitGuardSymbols.error
        }
    }

    var color: Color {
        switch self {
        case .active: return BitGuardColors.statusSecure
        case .warning: return BitGuardColors.statusWarning
        case .inactive: return BitGuardColors.statusError
        }
    }
}

// Placeholder views for navigation
private struct BackupView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Backup functionality coming soon")
            .font(BitGuardTypography.body)
            .navigationTitle("Backup Wallet")
    }
}

private struct RecoveryTestView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Recovery test functionality coming soon")
            .font(BitGuardTypography.body)
            .navigationTitle("Test Recovery")
    }
}

private struct SigningDevicesView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Signing devices management coming soon")
            .font(BitGuardTypography.body)
            .navigationTitle("Signing Devices")
    }
}

private struct TransactionPoliciesView: View {
    @ObservedObject var viewModel: WalletViewModel

    var body: some View {
        Text("Transaction policies coming soon")
            .font(BitGuardTypography.body)
            .navigationTitle("Transaction Policies")
    }
}