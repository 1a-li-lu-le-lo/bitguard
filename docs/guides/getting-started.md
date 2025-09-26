# Getting Started with BitGuard

## 🚀 Quick Setup

### Prerequisites
- iOS 17.0+ device with Secure Enclave
- Xcode 15.0+
- Swift 5.9+

### Installation

```bash
git clone https://github.com/your-org/bitguard.git
cd bitguard/ios
swift package resolve
swift build
```

### First Run

1. **Initialize Wallet Service**
```swift
import BitGuardKit

let walletService = CompleteWalletService(
    repository: WalletRepository(),
    secureEnclaveManager: ProductionSafeSecureEnclaveManager(),
    addressManager: ProperAddressManager(network: .mainnet),
    networkService: NetworkService()
)
```

2. **Create Your First Wallet**
```swift
let request = CreateWalletRequest(
    name: "My Secure Wallet",
    type: .multisig,
    config: MultisigConfiguration(
        requiredSignatures: 2,
        totalCosigners: 3,
        cosigners: [],
        scriptType: .p2wsh
    ),
    network: .mainnet,
    includeDeviceKey: true
)

let wallet = try await walletService.createWallet(request)
```

## 🔐 Security Setup

### Enable Biometric Authentication
```swift
let enclaveManager = ProductionSafeSecureEnclaveManager()
try await enclaveManager.authenticateUser()
```

### Configure Hardware Wallet
```swift
let hardwareManager = HardwareWalletManager()
let devices = try await hardwareManager.startDiscovery(type: .ledger)
let hwWallet = try await hardwareManager.connect(to: devices.first!)
```

## 💰 Basic Operations

### Receive Bitcoin
```swift
let address = try await walletService.generateReceiveAddress(walletId: wallet.id)
print("Send Bitcoin to: \(address)")
```

### Send Transaction
```swift
let txRequest = CreateTransactionRequest(
    walletId: wallet.id,
    outputs: [
        TransactionOutput(
            address: "bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh",
            amount: 50000 // satoshis
        )
    ],
    feeRate: 10 // sats/vB
)

let transaction = try await walletService.createTransaction(txRequest)
let signedTx = try await walletService.signTransaction(wallet.id, transaction.id)
let broadcast = try await walletService.broadcastTransaction(signedTx.id)
```

## 🛡️ Security Best Practices

### 1. Always Use Mainnet for Production
```swift
let addressManager = ProperAddressManager(network: .mainnet)
```

### 2. Enable Device Key Protection
```swift
let request = CreateWalletRequest(
    name: "Production Wallet",
    // ... other config
    includeDeviceKey: true // Always true for production
)
```

### 3. Verify Addresses
```swift
let isValid = try addressManager.validateAddress(address, network: .mainnet)
guard isValid else { throw WalletError.invalidAddress }
```

## 🧪 Testing Your Setup

```bash
# Run basic tests
swift test

# Run security validation
swift test --filter SecurityTests
swift test --filter PerfectSecurityScanner
```

## 📱 iOS Integration

### Add to Xcode Project
1. Add BitGuard as Package Dependency
2. Import BitGuardKit in your view controllers
3. Configure permissions in Info.plist:

```xml
<key>NSFaceIDUsageDescription</key>
<string>BitGuard uses Face ID to secure your Bitcoin keys</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>BitGuard connects to hardware wallets via Bluetooth</string>
```

## ⚠️ Common Issues

### Build Errors
- Ensure iOS 17.0+ deployment target
- Update to latest Xcode version
- Clear derived data: `rm -rf ~/Library/Developer/Xcode/DerivedData`

### Authentication Failures
- Check Face ID/Touch ID is enabled
- Verify device supports Secure Enclave
- Reset biometric settings if needed

### Hardware Wallet Issues
- Enable Bluetooth permissions
- Update hardware wallet firmware
- Check compatibility list

## 🔄 Next Steps

1. [Creating Wallets](./creating-wallets.md) - Advanced wallet configuration
2. [Sending Transactions](./sending-transactions.md) - Transaction management
3. [Hardware Wallets](./hardware-wallets.md) - Device integration
4. [Security Best Practices](./security-best-practices.md) - Maximizing security