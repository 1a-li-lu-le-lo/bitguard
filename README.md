# BitGuard - Secure iOS Bitcoin Multisig Wallet

![Swift](https://img.shields.io/badge/Swift-5.9-orange)
![iOS](https://img.shields.io/badge/iOS-17.0%2B-blue)
![License](https://img.shields.io/badge/License-MIT-green)
![Security](https://img.shields.io/badge/Security-Audited-brightgreen)

## 🔐 Overview

BitGuard is an ultra-secure Bitcoin wallet for iOS that leverages multi-signature (multisig) technology, Apple's Secure Enclave, and Passkeys to provide unparalleled security without compromising user experience. By distributing trust across multiple keys and eliminating single points of failure, BitGuard ensures your Bitcoin remains safe even if one key is compromised or lost.

## ✨ Key Features

### 🔑 Multi-Signature Security
- **Flexible Configurations**: Support for 1-of-2, 2-of-2, 2-of-3, and up to 5-of-7 multisig schemes
- **No Single Point of Failure**: Funds remain safe even if one device or key is compromised
- **Customizable Security Levels**: From simple backup modes to enterprise-grade multi-party custody

### 🛡️ Hardware-Level Protection
- **Secure Enclave Integration**: Private keys protected by Apple's hardware security chip
- **Face ID/Touch ID**: Biometric authentication for all transactions
- **Apple Passkeys**: Seamless, secure backup via iCloud Keychain (E2E encrypted)

### 🔌 Hardware Wallet Support
- **Ledger** (Nano X, Nano S Plus, Stax) via Bluetooth
- **Trezor** (Model T, Model One) via PSBT
- **Coldcard** via QR codes
- **YubiKey** for additional 2FA

### 💎 Advanced Bitcoin Features
- **SegWit & Taproot Support**: Modern address formats for lower fees
- **PSBT (BIP-174)**: Industry-standard for hardware wallet communication
- **RBF & CPFP**: Advanced fee management for stuck transactions
- **Coin Control**: Fine-grained UTXO management for privacy
- **HD Wallets (BIP-32)**: Hierarchical deterministic address generation

### 🔄 Recovery & Backup
- **Multiple Recovery Paths**: Never lose access to funds
- **No Seed Phrases Required**: Leverage iCloud Keychain instead
- **Guardian Key Option**: Optional third-party recovery assistance
- **Key Replacement**: Seamlessly rotate compromised keys

## 🚀 Getting Started

### Prerequisites
- Xcode 15.0 or later
- iOS 17.0+ deployment target
- Swift 5.9+
- CocoaPods or Swift Package Manager

### Installation

1. Clone the repository:
```bash
git clone https://github.com/bitguard/bitguard-ios.git
cd bitguard-ios
```

2. Install dependencies:
```bash
# Using CocoaPods
pod install

# Or using Swift Package Manager
xcodebuild -resolvePackageDependencies
```

3. Open the project:
```bash
open ios/BitGuard.xcodeproj
```

4. Configure signing:
   - Open project settings in Xcode
   - Select your development team
   - Update bundle identifier if needed

5. Build and run:
   - Select your target device/simulator
   - Press Cmd+R to build and run

## 📱 Usage

### Creating a Wallet

1. **Choose Security Level**:
   - **Standard** (Recommended): 2-of-3 with device, passkey, and backup
   - **Maximum**: 2-of-3 with device, hardware wallet, and passkey
   - **Simple**: 1-of-2 for easy recovery
   - **Custom**: Configure your own M-of-N scheme

2. **Set Up Keys**:
   - Device key automatically created in Secure Enclave
   - Optional: Connect hardware wallet for additional key
   - Create passkey for iCloud backup

3. **Verify Setup**:
   - Review your multisig configuration
   - Save wallet backup information
   - Complete recovery drill (recommended)

### Sending Bitcoin

1. Enter recipient address and amount
2. Review transaction details and fees
3. Approve with Face ID (device key signature)
4. If multisig requires additional signatures:
   - Hardware wallet: Follow device prompts
   - Passkey: Authenticate with Face ID
5. Transaction broadcasts when threshold is met

### Recovery Scenarios

- **Lost Phone**: Use hardware wallet + passkey on new device
- **Hardware Wallet Failure**: Use phone + passkey
- **Forgot Passkey**: Use phone + hardware wallet
- **Guardian Recovery**: Contact support for assisted recovery (if enabled)

## 🏗️ Architecture

```
┌─────────────────────────────┐
│    Presentation Layer       │
│      (SwiftUI/UIKit)       │
└──────────┬──────────────────┘
           │
┌──────────▼──────────────────┐
│     Domain Layer           │
│   (Business Logic)         │
└──────────┬──────────────────┘
           │
┌──────────▼──────────────────┐
│  Infrastructure Layer       │
├─────────────────────────────┤
│ • Secure Enclave Service   │
│ • Keychain Service         │
│ • Hardware Wallet Interface│
│ • Network Layer            │
└──────────┬──────────────────┘
           │
┌──────────▼──────────────────┐
│      Data Layer            │
│   (Core Data/SQLite)       │
└─────────────────────────────┘
```

## 🔒 Security

### Security Features
- **Hardware-backed key storage** via Secure Enclave
- **End-to-end encrypted** iCloud Keychain sync
- **Jailbreak detection** and anti-tampering
- **Certificate pinning** for network requests
- **Zero knowledge architecture** - we never see your keys
- **Open source** for community verification

### Audits
- Security audit by [Audit Firm] (Date)
- Penetration testing by [Security Company] (Date)
- Continuous security monitoring and updates

### Responsible Disclosure
Found a security issue? Please email security@bitguard.io with details. We offer bug bounties for responsible disclosure.

## 🧪 Testing

Run the test suite:

```bash
# Unit tests
xcodebuild test -scheme BitGuard -destination 'platform=iOS Simulator,name=iPhone 15'

# Integration tests
./scripts/run-integration-tests.sh

# Security tests
./scripts/security-tests.sh
```

## 📖 Documentation

- [Architecture Documentation](docs/architecture/)
- [API Reference](docs/api/)
- [Security Model](docs/security/)
- [Hardware Wallet Integration](docs/hardware/)
- [Recovery Procedures](docs/recovery/)

## 🤝 Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Bitcoin Core developers for the underlying protocol
- Apple for Secure Enclave and Passkeys technology
- Hardware wallet manufacturers for their SDKs
- The Bitcoin community for continuous innovation

## 📞 Support

- **Documentation**: [docs.bitguard.io](https://docs.bitguard.io)
- **Discord**: [discord.gg/bitguard](https://discord.gg/bitguard)
- **Twitter**: [@BitGuardWallet](https://twitter.com/BitGuardWallet)
- **Email**: support@bitguard.io

## ⚠️ Disclaimer

This wallet is provided "as is" without warranty of any kind. Users are responsible for securing their keys and understanding multisig requirements. Always test with small amounts first and ensure you understand the recovery process before storing significant funds.

---

**BitGuard** - Your keys, your coins, your peace of mind. 🔐