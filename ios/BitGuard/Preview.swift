//
//  Preview.swift
//  BitGuard
//
//  SwiftUI preview for command line testing
//

import SwiftUI

// Simple preview that can be compiled without full Xcode
struct BitGuardPreview: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "shield.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)

            Text("BitGuard")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("Secure Bitcoin Wallet")
                .font(.subheadline)
                .foregroundColor(.secondary)

            VStack(spacing: 12) {
                HStack {
                    Text("Balance:")
                    Spacer()
                    Text("0.12345678 BTC")
                        .font(.system(.body, design: .monospaced))
                }

                HStack {
                    Text("Available:")
                    Spacer()
                    Text("0.12000000 BTC")
                        .font(.system(.body, design: .monospaced))
                }

                HStack {
                    Text("Pending:")
                    Spacer()
                    Text("0.00345678 BTC")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(.orange)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)

            Button("Send Bitcoin") {
                print("Send button tapped")
            }
            .buttonStyle(.borderedProminent)

            Button("Receive Bitcoin") {
                print("Receive button tapped")
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
}

// For command line compilation test
@main
struct PreviewApp: App {
    var body: some Scene {
        WindowGroup {
            BitGuardPreview()
        }
    }
}