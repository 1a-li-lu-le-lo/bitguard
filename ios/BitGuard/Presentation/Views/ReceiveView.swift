//
//  ReceiveView.swift
//  BitGuard
//
//  Receive interface with address generation and QR codes.
//

import SwiftUI
import CoreImage.CIFilterBuiltins

public struct ReceiveView: View {
    @ObservedObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var currentAddress: BitcoinAddress?
    @State private var requestAmount: String = ""
    @State private var requestMemo: String = ""
    @State private var showingShareSheet = false
    @State private var shareText = ""
    @State private var isGeneratingAddress = false
    @State private var showingError = false
    @State private var errorMessage = ""

    public var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    addressSection
                    qrCodeSection
                    paymentRequestSection
                    recentAddressesSection
                }
                .padding()
            }
            .navigationTitle("Receive Bitcoin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            generateNewAddress()
                        } label: {
                            Label("New Address", systemImage: "plus.circle")
                        }

                        Button {
                            shareAddress()
                        } label: {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        .disabled(currentAddress == nil)

                        Button {
                            copyAddress()
                        } label: {
                            Label("Copy Address", systemImage: "doc.on.doc")
                        }
                        .disabled(currentAddress == nil)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                ShareSheet(items: [shareText])
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK") {
                    errorMessage = ""
                }
            } message: {
                Text(errorMessage)
            }
            .task {
                await loadCurrentAddress()
            }
        }
    }

    // MARK: - Address Section

    private var addressSection: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Bitcoin Address")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                if isGeneratingAddress {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Button("New") {
                        generateNewAddress()
                    }
                    .font(.subheadline)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            if let address = currentAddress {
                VStack(spacing: 12) {
                    Text(address.address)
                        .font(.system(.body, design: .monospaced))
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(8)
                        .onTapGesture {
                            copyAddress()
                        }

                    HStack {
                        AddressTypeBadge(type: address.type)

                        Text("•")
                            .foregroundColor(.secondary)

                        Text("Index \(address.index)")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        if address.isUsed {
                            Text("•")
                                .foregroundColor(.secondary)

                            Text("Used")
                                .font(.caption)
                                .foregroundColor(.orange)
                        }
                    }
                }
            } else {
                VStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(.secondarySystemBackground))
                        .frame(height: 60)
                        .overlay {
                            Text("No address available")
                                .foregroundColor(.secondary)
                        }

                    Button("Generate Address") {
                        generateNewAddress()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    // MARK: - QR Code Section

    private var qrCodeSection: some View {
        VStack(spacing: 16) {
            Text("QR Code")
                .font(.headline)
                .fontWeight(.semibold)

            if let qrImage = generateQRCode() {
                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 200, height: 200)
                    .background(Color.white)
                    .cornerRadius(12)
                    .onTapGesture {
                        shareQRCode()
                    }
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
                    .frame(width: 200, height: 200)
                    .overlay {
                        VStack {
                            Image(systemName: "qrcode")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)

                            Text("Generate address first")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
            }

            Text("Tap to share QR code")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    // MARK: - Payment Request Section

    private var paymentRequestSection: some View {
        VStack(spacing: 16) {
            Text("Payment Request (Optional)")
                .font(.headline)
                .fontWeight(.semibold)

            VStack(spacing: 12) {
                HStack {
                    TextField("0.00", text: $requestAmount)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)

                    Text("BTC")
                        .font(.headline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                }

                TextField("What's this payment for?", text: $requestMemo)
                    .textFieldStyle(.roundedBorder)
            }

            if !requestAmount.isEmpty || !requestMemo.isEmpty {
                Button("Update QR Code") {
                    // QR code will update automatically via computed property
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    // MARK: - Recent Addresses Section

    private var recentAddressesSection: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Recent Addresses")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                Button("View All") {
                    // Navigate to all addresses view
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }

            // Placeholder for recent addresses list
            LazyVStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    RecentAddressRow(
                        address: "bc1q...\(index)",
                        isUsed: index == 0,
                        balance: index == 0 ? 0.001 : 0
                    )
                }
            }
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    // MARK: - Helper Methods

    private func loadCurrentAddress() async {
        guard let address = await viewModel.generateReceiveAddress() else {
            errorMessage = "Failed to generate receive address"
            showingError = true
            return
        }

        currentAddress = address
    }

    private func generateNewAddress() {
        isGeneratingAddress = true

        Task {
            let address = await viewModel.generateReceiveAddress()

            await MainActor.run {
                isGeneratingAddress = false

                if let address = address {
                    currentAddress = address
                } else {
                    errorMessage = "Failed to generate new address"
                    showingError = true
                }
            }
        }
    }

    private func generateQRCode() -> UIImage? {
        guard let address = currentAddress else { return nil }

        let qrData = buildBitcoinURI(
            address: address.address,
            amount: requestAmount.isEmpty ? nil : requestAmount,
            message: requestMemo.isEmpty ? nil : requestMemo
        )

        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.setValue(qrData.data(using: .utf8), forKey: "inputMessage")
        filter.setValue("H", forKey: "inputCorrectionLevel")

        guard let outputImage = filter.outputImage else { return nil }

        // Scale up the QR code
        let scaleX = 200 / outputImage.extent.size.width
        let scaleY = 200 / outputImage.extent.size.height
        let transformedImage = outputImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

        guard let cgImage = context.createCGImage(transformedImage, from: transformedImage.extent) else { return nil }

        return UIImage(cgImage: cgImage)
    }

    private func buildBitcoinURI(address: String, amount: String?, message: String?) -> String {
        var uri = "bitcoin:\(address)"
        var params: [String] = []

        if let amount = amount, !amount.isEmpty {
            params.append("amount=\(amount)")
        }

        if let message = message, !message.isEmpty {
            let encodedMessage = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? message
            params.append("message=\(encodedMessage)")
        }

        if !params.isEmpty {
            uri += "?" + params.joined(separator: "&")
        }

        return uri
    }

    private func shareAddress() {
        guard let address = currentAddress else { return }

        shareText = buildBitcoinURI(
            address: address.address,
            amount: requestAmount.isEmpty ? nil : requestAmount,
            message: requestMemo.isEmpty ? nil : requestMemo
        )
        showingShareSheet = true
    }

    private func shareQRCode() {
        shareAddress()
    }

    private func copyAddress() {
        guard let address = currentAddress else { return }

        UIPasteboard.general.string = address.address

        // Show copied feedback (in production, would use proper toast/alert)
        let impactFeedback = UIImpactFeedbackGenerator(style: .light)
        impactFeedback.impactOccurred()
    }
}

// MARK: - Supporting Views

private struct AddressTypeBadge: View {
    let type: AddressType

    var body: some View {
        Text(type.displayName)
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(badgeColor.opacity(0.1))
            .foregroundColor(badgeColor)
            .cornerRadius(4)
    }

    private var badgeColor: Color {
        switch type {
        case .p2wpkh, .p2wsh: return .green
        case .p2tr: return .purple
        case .p2sh: return .orange
        case .p2pkh: return .blue
        }
    }
}

private struct RecentAddressRow: View {
    let address: String
    let isUsed: Bool
    let balance: Double

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(address)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.primary)

                    if isUsed {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                    }
                }

                Text(isUsed ? "Used" : "Unused")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("₿\(balance, specifier: "%.8f")")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(balance > 0 ? .primary : .secondary)

                Button("Copy") {
                    UIPasteboard.general.string = address
                }
                .font(.caption2)
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - ShareSheet

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}