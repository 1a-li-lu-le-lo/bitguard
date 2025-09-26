//
//  SendTransactionView.swift
//  BitGuard
//
//  Send transaction interface with fee estimation and signing.
//

import SwiftUI
import Combine

public struct SendTransactionView: View {
    @ObservedObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var recipientAddress = ""
    @State private var amountText = ""
    @State private var selectedCurrency: Currency = .btc
    @State private var memo = ""
    @State private var feeRate: Double = 1.0
    @State private var feeSelection: FeeSelection = .normal
    @State private var showingAddressScanner = false
    @State private var showingFeeSelector = false
    @State private var showingConfirmation = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var isCreatingTransaction = false
    @State private var createdTransaction: Transaction?
    @State private var addressValidation: AddressValidation = .none

    public var body: some View {
        NavigationView {
            Form {
                recipientSection
                amountSection
                feeSection
                memoSection
                reviewSection
            }
            .navigationTitle("Send Bitcoin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Review") {
                        showingConfirmation = true
                    }
                    .disabled(!isFormValid || isCreatingTransaction)
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showingAddressScanner) {
                QRCodeScannerView { scannedAddress in
                    recipientAddress = scannedAddress
                    validateAddress()
                }
            }
            .sheet(isPresented: $showingFeeSelector) {
                FeeSelectionView(
                    selection: $feeSelection,
                    customRate: $feeRate
                )
            }
            .sheet(isPresented: $showingConfirmation) {
                if let transaction = createdTransaction {
                    TransactionConfirmationView(
                        transaction: transaction,
                        viewModel: viewModel,
                        onDismiss: dismiss
                    )
                }
            }
            .alert("Transaction Error", isPresented: $showingError) {
                Button("OK") {
                    errorMessage = ""
                }
            } message: {
                Text(errorMessage)
            }
        }
    }

    // MARK: - Form Sections

    private var recipientSection: some View {
        Section("Recipient") {
            HStack {
                TextField("Bitcoin address", text: $recipientAddress)
                    .textFieldStyle(.plain)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .onChange(of: recipientAddress) { _ in
                        validateAddress()
                    }

                Button {
                    showingAddressScanner = true
                } label: {
                    Image(systemName: "qrcode.viewfinder")
                        .foregroundColor(.blue)
                }
            }

            if addressValidation != .none {
                HStack {
                    Image(systemName: addressValidation.icon)
                        .foregroundColor(addressValidation.color)

                    Text(addressValidation.message)
                        .font(.caption)
                        .foregroundColor(addressValidation.color)
                }
            }
        }
    }

    private var amountSection: some View {
        Section("Amount") {
            HStack {
                TextField("0.00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.plain)
                    .font(.title2)
                    .fontWeight(.medium)

                Spacer()

                Button {
                    selectedCurrency = selectedCurrency == .btc ? .usd : .btc
                    convertAmount()
                } label: {
                    HStack(spacing: 4) {
                        Text(selectedCurrency.symbol)
                            .font(.title2)
                            .fontWeight(.medium)

                        Image(systemName: "arrow.2.squarepath")
                            .font(.caption)
                    }
                    .foregroundColor(.blue)
                }
            }

            HStack {
                Text("Available: \(viewModel.formattedBalance)")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                Button("Max") {
                    setMaxAmount()
                }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
    }

    private var feeSection: some View {
        Section("Transaction Fee") {
            Button {
                showingFeeSelector = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fee Rate")
                            .font(.headline)

                        Text("\(feeSelection.displayName) • \(feeRate, specifier: "%.1f") sats/vB")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Text("₿ \(estimatedFee, specifier: "%.8f")")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var memoSection: some View {
        Section("Memo (Optional)") {
            TextField("Add a note for your records", text: $memo, axis: .vertical)
                .lineLimit(3, reservesSpace: true)
        }
    }

    private var reviewSection: some View {
        Section("Transaction Summary") {
            SummaryRow(label: "Sending", value: amountDisplay)
            SummaryRow(label: "Network Fee", value: "₿ \(estimatedFee, specifier: "%.8f")")
            SummaryRow(
                label: "Total",
                value: "₿ \(totalAmount, specifier: "%.8f")",
                isTotal: true
            )

            if totalAmount > viewModel.totalBalance.available.btc {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)

                    Text("Insufficient balance")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
        }
    }

    // MARK: - Computed Properties

    private var isFormValid: Bool {
        !recipientAddress.isEmpty &&
        !amountText.isEmpty &&
        addressValidation == .valid &&
        amount > 0 &&
        totalAmount <= viewModel.totalBalance.available.btc
    }

    private var amount: Decimal {
        Decimal(string: amountText) ?? 0
    }

    private var amountInSatoshis: Satoshi {
        if selectedCurrency == .btc {
            return Satoshi(btc: amount)
        } else {
            // Convert from fiat to BTC first
            guard let rate = viewModel.exchangeRate else { return Satoshi(0) }
            let btcAmount = amount / rate
            return Satoshi(btc: btcAmount)
        }
    }

    private var amountDisplay: String {
        if selectedCurrency == .btc {
            return "₿ \(amount, specifier: "%.8f")"
        } else {
            return "\(selectedCurrency.symbol)\(amount, specifier: "%.2f")"
        }
    }

    private var estimatedFee: Decimal {
        // Simplified fee calculation
        // In production, would use proper transaction size estimation
        let estimatedSize = 250 // bytes
        let feeInSatoshis = Double(estimatedSize) * feeRate
        return Decimal(feeInSatoshis) / 100_000_000
    }

    private var totalAmount: Decimal {
        amount + estimatedFee
    }

    // MARK: - Actions

    private func validateAddress() {
        guard !recipientAddress.isEmpty else {
            addressValidation = .none
            return
        }

        // Validate address format
        let network: BitcoinNetwork = .mainnet // Get from config
        let isValid = BitcoinAddressValidator.validate(recipientAddress, network: network)

        if isValid {
            addressValidation = .valid
        } else {
            addressValidation = .invalid
        }
    }

    private func convertAmount() {
        // Convert between BTC and fiat
        guard let rate = viewModel.exchangeRate,
              let currentAmount = Decimal(string: amountText) else { return }

        if selectedCurrency == .btc {
            // Converting from fiat to BTC
            let btcAmount = currentAmount / rate
            amountText = String(describing: btcAmount)
        } else {
            // Converting from BTC to fiat
            let fiatAmount = currentAmount * rate
            amountText = String(describing: fiatAmount)
        }
    }

    private func setMaxAmount() {
        let maxAmount = viewModel.totalBalance.available.btc - estimatedFee
        if maxAmount > 0 {
            selectedCurrency = .btc
            amountText = String(describing: maxAmount)
        }
    }

    private func createTransaction() {
        guard isFormValid else { return }

        isCreatingTransaction = true

        Task {
            let transaction = await viewModel.createTransaction(
                to: recipientAddress,
                amount: amountInSatoshis,
                feeRate: feeRate,
                memo: memo.isEmpty ? nil : memo
            )

            await MainActor.run {
                isCreatingTransaction = false

                if let transaction = transaction {
                    createdTransaction = transaction
                    showingConfirmation = true
                } else {
                    errorMessage = "Failed to create transaction"
                    showingError = true
                }
            }
        }
    }
}

// MARK: - Supporting Views

private struct SummaryRow: View {
    let label: String
    let value: String
    let isTotal: Bool

    init(label: String, value: String, isTotal: Bool = false) {
        self.label = label
        self.value = value
        self.isTotal = isTotal
    }

    var body: some View {
        HStack {
            Text(label)
                .font(isTotal ? .headline : .body)
                .fontWeight(isTotal ? .semibold : .regular)

            Spacer()

            Text(value)
                .font(isTotal ? .headline : .body)
                .fontWeight(isTotal ? .semibold : .regular)
                .foregroundColor(isTotal ? .primary : .secondary)
        }
        .padding(.vertical, isTotal ? 4 : 0)
    }
}

// MARK: - Helper Types

private enum AddressValidation {
    case none
    case valid
    case invalid

    var icon: String {
        switch self {
        case .none: return ""
        case .valid: return "checkmark.circle.fill"
        case .invalid: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .none: return .clear
        case .valid: return .green
        case .invalid: return .red
        }
    }

    var message: String {
        switch self {
        case .none: return ""
        case .valid: return "Valid address"
        case .invalid: return "Invalid address"
        }
    }
}

public enum FeeSelection: CaseIterable {
    case slow
    case normal
    case fast
    case custom

    var displayName: String {
        switch self {
        case .slow: return "Slow"
        case .normal: return "Normal"
        case .fast: return "Fast"
        case .custom: return "Custom"
        }
    }

    var estimatedTime: String {
        switch self {
        case .slow: return "~60 min"
        case .normal: return "~20 min"
        case .fast: return "~10 min"
        case .custom: return "Custom"
        }
    }

    var suggestedRate: Double {
        switch self {
        case .slow: return 1.0
        case .normal: return 3.0
        case .fast: return 6.0
        case .custom: return 1.0
        }
    }
}

// Placeholder views
private struct QRCodeScannerView: View {
    let onScan: (String) -> Void

    var body: some View {
        Text("QR Scanner placeholder")
            .onAppear {
                // Simulate scan
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    onScan("bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kw508d6qejxtdg4y5r3zarvary0c5xw7k8")
                }
            }
    }
}

private struct FeeSelectionView: View {
    @Binding var selection: FeeSelection
    @Binding var customRate: Double
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                ForEach(FeeSelection.allCases, id: \.self) { option in
                    Button {
                        selection = option
                        if option != .custom {
                            customRate = option.suggestedRate
                        }
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(option.displayName)
                                    .font(.headline)
                                Text(option.estimatedTime)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            if selection == option {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Fee Selection")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct TransactionConfirmationView: View {
    let transaction: Transaction
    @ObservedObject var viewModel: WalletViewModel
    let onDismiss: () -> Void

    var body: some View {
        NavigationView {
            VStack {
                Text("Transaction confirmation placeholder")

                Button("Sign & Send") {
                    // Handle transaction signing
                    onDismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .navigationTitle("Confirm Transaction")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}