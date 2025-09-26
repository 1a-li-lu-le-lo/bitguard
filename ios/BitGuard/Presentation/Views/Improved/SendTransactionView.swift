//
//  SendTransactionView.swift (HIG-Improved)
//  BitGuard
//
//  Apple HIG-compliant transaction send flow with enhanced UX patterns.
//

import SwiftUI
import Combine

public struct SendTransactionView: View {
    @ObservedObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    // Form state
    @State private var recipientAddress = ""
    @State private var amountText = ""
    @State private var selectedCurrency: Currency = .btc
    @State private var memo = ""
    @State private var feeRate: Double = 1.0
    @State private var feeSelection: FeeSelection = .normal

    // UI state
    @State private var showingAddressScanner = false
    @State private var showingContactPicker = false
    @State private var showingFeeSelector = false
    @State private var showingConfirmation = false
    @State private var focusedField: FocusField?

    // Validation state
    @State private var addressValidation: AddressValidation = .none
    @State private var amountValidation: AmountValidation = .none
    @State private var formErrors: [FormError] = []

    // Transaction state
    @State private var isCreatingTransaction = false
    @State private var createdTransaction: Transaction?

    // Focus management
    @FocusState private var isAddressFocused: Bool
    @FocusState private var isAmountFocused: Bool
    @FocusState private var isMemoFocused: Bool

    public var body: some View {
        NavigationView {
            formContent
                .navigationTitle("Send Bitcoin")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    toolbarContent
                }
                .background(BitGuardColors.backgroundGrouped)
                .sheet(isPresented: $showingAddressScanner) {
                    QRCodeScannerView { scannedAddress in
                        recipientAddress = scannedAddress
                        validateAddress()
                        hapticFeedback(.success)
                    }
                }
                .sheet(isPresented: $showingContactPicker) {
                    ContactPickerView { selectedContact in
                        recipientAddress = selectedContact.address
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
                .alert("Transaction Error", isPresented: .constant(!formErrors.isEmpty)) {
                    Button("OK") {
                        formErrors.removeAll()
                    }
                } message: {
                    if let firstError = formErrors.first {
                        Text(firstError.localizedDescription)
                            .font(BitGuardTypography.body)
                    }
                }
                .onChange(of: recipientAddress) { _ in
                    validateAddress()
                }
                .onChange(of: amountText) { _ in
                    validateAmount()
                }
                .onAppear {
                    setupInitialFocus()
                }
        }
    }

    // MARK: - Form Content

    private var formContent: some View {
        Form {
            recipientSection
            amountSection
            feeSection
            memoSection

            if isFormValid {
                reviewSection
            }
        }
        .scrollContentBackground(.hidden)
        .background(BitGuardColors.backgroundGrouped)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button("Cancel") {
                dismiss()
            }
            .font(BitGuardTypography.subheadline)
            .foregroundColor(BitGuardColors.labelSecondary)
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            Button("Review") {
                createAndReviewTransaction()
            }
            .font(BitGuardTypography.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(isFormValid ? BitGuardColors.primaryBlue : BitGuardColors.labelTertiary)
            .disabled(!isFormValid || isCreatingTransaction)
            .accessibilityHint(isFormValid ? "Review transaction details" : "Complete form to continue")
        }
    }

    // MARK: - Recipient Section

    private var recipientSection: some View {
        Section {
            VStack(alignment: .leading, spacing: BitGuardSpacing.sm) {
                // Address input field
                HStack(spacing: BitGuardSpacing.md) {
                    VStack(alignment: .leading, spacing: BitGuardSpacing.xs) {
                        Text("Recipient Address")
                            .font(BitGuardTypography.footnote)
                            .foregroundColor(BitGuardColors.labelSecondary)

                        TextField("Enter Bitcoin address", text: $recipientAddress)
                            .font(BitGuardTypography.body)
                            .fontDesign(.monospaced)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .focused($isAddressFocused)
                            .textFieldStyle(.plain)
                            .accessibilityLabel("Recipient Bitcoin address")
                    }

                    // Action buttons
                    HStack(spacing: BitGuardSpacing.xs) {
                        Button {
                            showingContactPicker = true
                        } label: {
                            Image(systemName: "person.circle")
                                .font(BitGuardTypography.title3)
                                .foregroundColor(BitGuardColors.primaryBlue)
                        }
                        .accessibilityLabel("Select from contacts")

                        Button {
                            showingAddressScanner = true
                        } label: {
                            Image(systemName: BitGuardSymbols.qrCodeScanner)
                                .font(BitGuardTypography.title3)
                                .foregroundColor(BitGuardColors.primaryBlue)
                        }
                        .accessibilityLabel("Scan QR code")
                    }
                }
                .padding(BitGuardSpacing.md)
                .background(BitGuardColors.backgroundTertiary)
                .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
                .overlay(
                    RoundedRectangle(cornerRadius: BitGuardSpacing.cornerRadiusSmall)
                        .stroke(addressBorderColor, lineWidth: 1)
                )

                // Address validation feedback
                if addressValidation != .none {
                    AddressValidationRow(validation: addressValidation)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: addressValidation)
        } header: {
            BitGuardLayout.sectionHeader("To")
        }
    }

    // MARK: - Amount Section

    private var amountSection: some View {
        Section {
            VStack(alignment: .leading, spacing: BitGuardSpacing.lg) {
                // Amount input
                VStack(alignment: .leading, spacing: BitGuardSpacing.xs) {
                    HStack {
                        Text("Amount")
                            .font(BitGuardTypography.footnote)
                            .foregroundColor(BitGuardColors.labelSecondary)

                        Spacer()

                        Button {
                            selectedCurrency = selectedCurrency == .btc ? .usd : .btc
                            convertAmount()
                            hapticFeedback(.light)
                        } label: {
                            HStack(spacing: BitGuardSpacing.xs) {
                                Text(selectedCurrency.symbol)
                                    .font(BitGuardTypography.subheadline)
                                    .fontWeight(.medium)

                                Image(systemName: BitGuardSymbols.exchange)
                                    .font(BitGuardTypography.caption1)
                            }
                            .foregroundColor(BitGuardColors.primaryBlue)
                        }
                        .accessibilityLabel("Switch currency to \(selectedCurrency == .btc ? "USD" : "Bitcoin")")
                    }

                    HStack {
                        TextField("0.00", text: $amountText)
                            .font(BitGuardTypography.financialLarge)
                            .keyboardType(.decimalPad)
                            .focused($isAmountFocused)
                            .textFieldStyle(.plain)
                            .accessibilityLabel("Transaction amount")

                        Text(selectedCurrency.symbol)
                            .font(BitGuardTypography.financialLarge)
                            .foregroundColor(BitGuardColors.labelSecondary)
                    }
                    .padding(BitGuardSpacing.md)
                    .background(BitGuardColors.backgroundTertiary)
                    .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
                    .overlay(
                        RoundedRectangle(cornerRadius: BitGuardSpacing.cornerRadiusSmall)
                            .stroke(amountBorderColor, lineWidth: 1)
                    )
                }

                // Balance and max button
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Available Balance")
                            .font(BitGuardTypography.caption1)
                            .foregroundColor(BitGuardColors.labelSecondary)

                        Text(viewModel.formattedBalance)
                            .font(BitGuardTypography.financialSmall)
                            .foregroundColor(BitGuardColors.labelPrimary)
                    }

                    Spacer()

                    Button("Max") {
                        setMaxAmount()
                        hapticFeedback(.light)
                    }
                    .buttonStyle(BitGuardComponentStyles.CompactButton())
                    .accessibilityHint("Set maximum available amount")
                }

                // Amount validation feedback
                if amountValidation != .none {
                    AmountValidationRow(validation: amountValidation)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: amountValidation)
        } header: {
            BitGuardLayout.sectionHeader("Amount")
        }
    }

    // MARK: - Fee Section

    private var feeSection: some View {
        Section {
            Button {
                showingFeeSelector = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: BitGuardSpacing.xs) {
                        HStack {
                            Text("Network Fee")
                                .font(BitGuardTypography.headline)
                                .foregroundColor(BitGuardColors.labelPrimary)

                            Spacer()

                            Text("₿ \(estimatedFee, specifier: "%.8f")")
                                .font(BitGuardTypography.financialMedium)
                                .foregroundColor(BitGuardColors.labelPrimary)
                        }

                        HStack {
                            Text(feeSelection.displayName)
                                .font(BitGuardTypography.subheadline)
                                .foregroundColor(BitGuardColors.primaryBlue)

                            Text("•")
                                .foregroundColor(BitGuardColors.labelTertiary)

                            Text("\(feeRate, specifier: "%.1f") sats/vB")
                                .font(BitGuardTypography.subheadline)
                                .foregroundColor(BitGuardColors.labelSecondary)

                            Spacer()

                            Text(feeSelection.estimatedTime)
                                .font(BitGuardTypography.caption1)
                                .foregroundColor(BitGuardColors.labelTertiary)
                        }
                    }

                    Image(systemName: BitGuardSymbols.forward)
                        .font(BitGuardTypography.caption1)
                        .foregroundColor(BitGuardColors.labelTertiary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Tap to change fee settings")
        } header: {
            BitGuardLayout.sectionHeader("Fee")
        }
    }

    // MARK: - Memo Section

    private var memoSection: some View {
        Section {
            VStack(alignment: .leading, spacing: BitGuardSpacing.xs) {
                Text("Memo (Optional)")
                    .font(BitGuardTypography.footnote)
                    .foregroundColor(BitGuardColors.labelSecondary)

                TextField("Add a note for your records", text: $memo, axis: .vertical)
                    .font(BitGuardTypography.body)
                    .focused($isMemoFocused)
                    .lineLimit(3, reservesSpace: true)
                    .textFieldStyle(.plain)
                    .padding(BitGuardSpacing.md)
                    .background(BitGuardColors.backgroundTertiary)
                    .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
                    .accessibilityLabel("Transaction memo")
            }
        } header: {
            BitGuardLayout.sectionHeader("Note")
        }
    }

    // MARK: - Review Section

    private var reviewSection: some View {
        Section {
            VStack(spacing: BitGuardSpacing.md) {
                // Transaction summary
                VStack(spacing: BitGuardSpacing.sm) {
                    SummaryRow(label: "Sending", value: amountDisplay, isHighlighted: true)
                    SummaryRow(label: "Network Fee", value: "₿ \(estimatedFee, specifier: "%.8f")")

                    Divider()
                        .background(BitGuardColors.separator)

                    SummaryRow(
                        label: "Total",
                        value: "₿ \(totalAmount, specifier: "%.8f")",
                        isTotal: true
                    )
                }

                // Insufficient balance warning
                if totalAmount > viewModel.totalBalance.available.btc {
                    InsufficientBalanceWarning()
                        .transition(.opacity.combined(with: .scale))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: totalAmount)
        } header: {
            BitGuardLayout.sectionHeader("Summary")
        }
    }

    // MARK: - Computed Properties

    private var isFormValid: Bool {
        !recipientAddress.isEmpty &&
        !amountText.isEmpty &&
        addressValidation == .valid &&
        amountValidation == .valid &&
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
        let estimatedSize = 250
        let feeInSatoshis = Double(estimatedSize) * feeRate
        return Decimal(feeInSatoshis) / 100_000_000
    }

    private var totalAmount: Decimal {
        amount + estimatedFee
    }

    private var addressBorderColor: Color {
        switch addressValidation {
        case .none: return BitGuardColors.separator
        case .valid: return BitGuardColors.statusSecure
        case .invalid: return BitGuardColors.statusError
        }
    }

    private var amountBorderColor: Color {
        switch amountValidation {
        case .none: return BitGuardColors.separator
        case .valid: return BitGuardColors.statusSecure
        case .invalid, .insufficientBalance: return BitGuardColors.statusError
        }
    }

    // MARK: - Validation Methods

    private func validateAddress() {
        guard !recipientAddress.isEmpty else {
            addressValidation = .none
            return
        }

        let network: BitcoinNetwork = .mainnet
        let isValid = BitcoinAddressValidator.validate(recipientAddress, network: network)

        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            addressValidation = isValid ? .valid : .invalid
        }
    }

    private func validateAmount() {
        guard !amountText.isEmpty else {
            amountValidation = .none
            return
        }

        guard amount > 0 else {
            amountValidation = .invalid
            return
        }

        let hasInsufficientBalance = totalAmount > viewModel.totalBalance.available.btc

        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            amountValidation = hasInsufficientBalance ? .insufficientBalance : .valid
        }
    }

    // MARK: - Action Methods

    private func convertAmount() {
        guard let rate = viewModel.exchangeRate,
              let currentAmount = Decimal(string: amountText) else { return }

        if selectedCurrency == .btc {
            let fiatAmount = currentAmount * rate
            amountText = String(describing: fiatAmount)
        } else {
            let btcAmount = currentAmount / rate
            amountText = String(describing: btcAmount)
        }
        validateAmount()
    }

    private func setMaxAmount() {
        let maxAmount = viewModel.totalBalance.available.btc - estimatedFee
        if maxAmount > 0 {
            selectedCurrency = .btc
            amountText = String(describing: maxAmount)
            validateAmount()
        }
    }

    private func createAndReviewTransaction() {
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
                    hapticFeedback(.success)
                } else {
                    formErrors.append(.transactionCreationFailed)
                    hapticFeedback(.error)
                }
            }
        }
    }

    private func setupInitialFocus() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isAddressFocused = true
        }
    }

    private func hapticFeedback(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }

    private func hapticFeedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
}

// MARK: - Supporting Views

private struct SummaryRow: View {
    let label: String
    let value: String
    let isTotal: Bool
    let isHighlighted: Bool

    init(label: String, value: String, isTotal: Bool = false, isHighlighted: Bool = false) {
        self.label = label
        self.value = value
        self.isTotal = isTotal
        self.isHighlighted = isHighlighted
    }

    var body: some View {
        HStack {
            Text(label)
                .font(isTotal ? BitGuardTypography.headline : BitGuardTypography.body)
                .fontWeight(isTotal ? .semibold : .regular)
                .foregroundColor(BitGuardColors.labelPrimary)

            Spacer()

            Text(value)
                .font(isTotal ? BitGuardTypography.financialMedium : BitGuardTypography.financialSmall)
                .fontWeight(isTotal ? .semibold : .regular)
                .foregroundColor(isHighlighted ? BitGuardColors.primaryBlue : BitGuardColors.labelPrimary)
        }
        .padding(.vertical, isTotal ? BitGuardSpacing.xs : 0)
        .accessibilityElement(children: .combine)
    }
}

private struct AddressValidationRow: View {
    let validation: AddressValidation

    var body: some View {
        HStack(spacing: BitGuardSpacing.sm) {
            Image(systemName: validation.icon)
                .font(BitGuardTypography.caption1)
                .foregroundColor(validation.color)

            Text(validation.message)
                .font(BitGuardTypography.caption1)
                .foregroundColor(validation.color)

            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct AmountValidationRow: View {
    let validation: AmountValidation

    var body: some View {
        HStack(spacing: BitGuardSpacing.sm) {
            Image(systemName: validation.icon)
                .font(BitGuardTypography.caption1)
                .foregroundColor(validation.color)

            Text(validation.message)
                .font(BitGuardTypography.caption1)
                .foregroundColor(validation.color)

            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct InsufficientBalanceWarning: View {
    var body: some View {
        HStack(spacing: BitGuardSpacing.sm) {
            Image(systemName: BitGuardSymbols.warning)
                .font(BitGuardTypography.subheadline)
                .foregroundColor(BitGuardColors.statusError)

            VStack(alignment: .leading, spacing: 2) {
                Text("Insufficient Balance")
                    .font(BitGuardTypography.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(BitGuardColors.statusError)

                Text("The total amount exceeds your available balance")
                    .font(BitGuardTypography.caption1)
                    .foregroundColor(BitGuardColors.labelSecondary)
            }

            Spacer()
        }
        .padding(BitGuardSpacing.md)
        .background(BitGuardColors.statusError.opacity(0.1))
        .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Insufficient balance warning")
    }
}

// MARK: - Validation Types

private enum AddressValidation {
    case none
    case valid
    case invalid

    var icon: String {
        switch self {
        case .none: return ""
        case .valid: return BitGuardSymbols.success
        case .invalid: return BitGuardSymbols.error
        }
    }

    var color: Color {
        switch self {
        case .none: return .clear
        case .valid: return BitGuardColors.statusSecure
        case .invalid: return BitGuardColors.statusError
        }
    }

    var message: String {
        switch self {
        case .none: return ""
        case .valid: return "Valid Bitcoin address"
        case .invalid: return "Invalid address format"
        }
    }
}

private enum AmountValidation {
    case none
    case valid
    case invalid
    case insufficientBalance

    var icon: String {
        switch self {
        case .none: return ""
        case .valid: return BitGuardSymbols.success
        case .invalid: return BitGuardSymbols.error
        case .insufficientBalance: return BitGuardSymbols.warning
        }
    }

    var color: Color {
        switch self {
        case .none: return .clear
        case .valid: return BitGuardColors.statusSecure
        case .invalid, .insufficientBalance: return BitGuardColors.statusError
        }
    }

    var message: String {
        switch self {
        case .none: return ""
        case .valid: return "Valid amount"
        case .invalid: return "Invalid amount"
        case .insufficientBalance: return "Insufficient balance"
        }
    }
}

private enum FocusField {
    case address
    case amount
    case memo
}

private enum FormError: LocalizedError {
    case transactionCreationFailed

    var errorDescription: String? {
        switch self {
        case .transactionCreationFailed:
            return "Failed to create transaction. Please check your inputs and try again."
        }
    }
}

// MARK: - Fee Selection Types

public enum FeeSelection: CaseIterable {
    case slow
    case normal
    case fast
    case custom

    var displayName: String {
        switch self {
        case .slow: return "Economy"
        case .normal: return "Standard"
        case .fast: return "Priority"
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

// MARK: - Placeholder Views

private struct QRCodeScannerView: View {
    let onScan: (String) -> Void

    var body: some View {
        NavigationView {
            VStack {
                Text("QR Scanner Implementation")
                    .font(BitGuardTypography.body)
                    .foregroundColor(BitGuardColors.labelSecondary)

                Button("Simulate Scan") {
                    onScan("bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kw508d6qejxtdg4y5r3zarvary0c5xw7k8")
                }
                .buttonStyle(BitGuardComponentStyles.PrimaryButton())
                .padding()
            }
            .navigationTitle("Scan QR Code")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct ContactPickerView: View {
    let onSelect: (BitcoinContact) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Text("Contact picker implementation")
                    .font(BitGuardTypography.body)
                    .foregroundColor(BitGuardColors.labelSecondary)
            }
            .navigationTitle("Select Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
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
                            VStack(alignment: .leading, spacing: BitGuardSpacing.xs) {
                                Text(option.displayName)
                                    .font(BitGuardTypography.headline)
                                    .foregroundColor(BitGuardColors.labelPrimary)

                                Text(option.estimatedTime)
                                    .font(BitGuardTypography.caption1)
                                    .foregroundColor(BitGuardColors.labelSecondary)
                            }

                            Spacer()

                            if selection == option {
                                Image(systemName: BitGuardSymbols.success)
                                    .foregroundColor(BitGuardColors.primaryBlue)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Fee Selection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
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
                Text("Transaction confirmation with HIG-compliant design")
                    .font(BitGuardTypography.body)
                    .foregroundColor(BitGuardColors.labelSecondary)

                Button("Sign & Send") {
                    onDismiss()
                }
                .buttonStyle(BitGuardComponentStyles.PrimaryButton())
                .padding()
            }
            .navigationTitle("Confirm Transaction")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct BitcoinContact {
    let name: String
    let address: String
}