# Creating Wallets

## 🏗️ Wallet Types

### Single-Signature Wallets
```swift
let singleSigRequest = CreateWalletRequest(
    name: "Personal Wallet",
    type: .singleSignature,
    config: SingleSignatureConfiguration(
        scriptType: .p2wpkh, // Native SegWit
        derivationPath: "m/84'/0'/0'" // BIP84 standard
    ),
    network: .mainnet,
    includeDeviceKey: true
)
```

### Multi-Signature Wallets
```swift
let multiSigRequest = CreateWalletRequest(
    name: "Corporate Treasury",
    type: .multisig,
    config: MultisigConfiguration(
        requiredSignatures: 2,
        totalCosigners: 3,
        cosigners: [
            Cosigner(
                name: "Device Key",
                xpub: deviceXpub,
                derivationPath: "m/48'/0'/0'/2'",
                keySource: .device
            ),
            Cosigner(
                name: "Ledger",
                xpub: ledgerXpub,
                derivationPath: "m/48'/0'/0'/2'",
                keySource: .hardware
            ),
            Cosigner(
                name: "Coldcard",
                xpub: coldcardXpub,
                derivationPath: "m/48'/0'/0'/2'",
                keySource: .hardware
            )
        ],
        scriptType: .p2wsh // SegWit v0 multisig
    ),
    network: .mainnet,
    includeDeviceKey: true
)
```

## 🔐 Script Types

### P2PKH (Legacy)
```swift
let legacyConfig = SingleSignatureConfiguration(
    scriptType: .p2pkh,
    derivationPath: "m/44'/0'/0'"
)
// Addresses start with '1'
// Higher fees, wider compatibility
```

### P2WPKH (Native SegWit)
```swift
let segwitConfig = SingleSignatureConfiguration(
    scriptType: .p2wpkh,
    derivationPath: "m/84'/0'/0'"
)
// Addresses start with 'bc1'
// Lower fees, modern standard
```

### P2SH-P2WPKH (Wrapped SegWit)
```swift
let wrappedConfig = SingleSignatureConfiguration(
    scriptType: .p2shP2wpkh,
    derivationPath: "m/49'/0'/0'"
)
// Addresses start with '3'
// Compatibility bridge
```

### P2WSH (Multisig SegWit)
```swift
let multisigConfig = MultisigConfiguration(
    requiredSignatures: 2,
    totalCosigners: 3,
    cosigners: cosigners,
    scriptType: .p2wsh
)
// Addresses start with 'bc1'
// Lowest fees for multisig
```

## 🗝️ Key Management

### Device Key Generation
```swift
// Automatically generates device key in Secure Enclave
let wallet = try await walletService.createWallet(request)
let deviceKey = wallet.deviceKey // Encrypted with Secure Enclave
```

### Hardware Wallet Integration
```swift
// Discover and connect to hardware wallet
let hardwareManager = HardwareWalletManager()
let ledger = try await hardwareManager.connect(type: .ledger)

// Get extended public key
let xpub = try await ledger.getExtendedPublicKey(
    derivationPath: "m/48'/0'/0'/2'"
)

// Add as cosigner
let cosigner = Cosigner(
    name: "Ledger Nano S Plus",
    xpub: xpub,
    derivationPath: "m/48'/0'/0'/2'",
    keySource: .hardware
)
```

### External Cosigners
```swift
// Import from another wallet
let externalCosigner = Cosigner(
    name: "External Wallet",
    xpub: "xpub6BosfCnifzxcFwrSzQiqu2DBVTshkCXacvNsWGYJVVhhawA7d4R5WSWGFNbi8Aw6ZRc1brxMyWMzG3DSSSSoekkudhUd9yLb6qx39T9nMdj",
    derivationPath: "m/48'/0'/0'/2'",
    keySource: .external
)
```

## 🏭 Production Configurations

### High-Security Corporate Wallet
```swift
let corporateWallet = CreateWalletRequest(
    name: "Corporate Treasury",
    type: .multisig,
    config: MultisigConfiguration(
        requiredSignatures: 3,
        totalCosigners: 5,
        cosigners: [
            // Executive devices
            Cosigner(name: "CEO Device", xpub: ceoXpub, keySource: .device),
            Cosigner(name: "CFO Device", xpub: cfoXpub, keySource: .device),
            Cosigner(name: "CTO Device", xpub: ctoXpub, keySource: .device),
            // Hardware security
            Cosigner(name: "Cold Storage", xpub: coldXpub, keySource: .hardware),
            Cosigner(name: "Backup HSM", xpub: hsmXpub, keySource: .hardware)
        ],
        scriptType: .p2wsh
    ),
    network: .mainnet,
    includeDeviceKey: true
)
```

### Personal Backup Wallet
```swift
let backupWallet = CreateWalletRequest(
    name: "Personal Backup",
    type: .multisig,
    config: MultisigConfiguration(
        requiredSignatures: 2,
        totalCosigners: 3,
        cosigners: [
            Cosigner(name: "Phone", xpub: phoneXpub, keySource: .device),
            Cosigner(name: "Hardware Wallet", xpub: hwXpub, keySource: .hardware),
            Cosigner(name: "Paper Backup", xpub: paperXpub, keySource: .external)
        ],
        scriptType: .p2wsh
    ),
    network: .mainnet,
    includeDeviceKey: true
)
```

## 🧪 Testing Wallets

### Testnet Configuration
```swift
let testWallet = CreateWalletRequest(
    name: "Development Wallet",
    type: .singleSignature,
    config: SingleSignatureConfiguration(
        scriptType: .p2wpkh,
        derivationPath: "m/84'/1'/0'" // Testnet coin type
    ),
    network: .testnet,
    includeDeviceKey: true
)
```

### Regtest for Development
```swift
let regtestWallet = CreateWalletRequest(
    name: "Regtest Wallet",
    type: .singleSignature,
    config: SingleSignatureConfiguration(
        scriptType: .p2wpkh,
        derivationPath: "m/84'/1'/0'"
    ),
    network: .regtest,
    includeDeviceKey: true
)
```

## 🔍 Wallet Validation

### Verify Configuration
```swift
func validateWalletConfig(_ config: MultisigConfiguration) throws {
    guard config.requiredSignatures > 0 else {
        throw WalletError.invalidConfiguration("Required signatures must be > 0")
    }

    guard config.requiredSignatures <= config.totalCosigners else {
        throw WalletError.invalidConfiguration("Required signatures cannot exceed total cosigners")
    }

    guard config.totalCosigners <= 15 else {
        throw WalletError.invalidConfiguration("Maximum 15 cosigners supported")
    }

    guard config.cosigners.count == config.totalCosigners else {
        throw WalletError.invalidConfiguration("Cosigner count mismatch")
    }
}
```

### Test Address Generation
```swift
let addresses = try await walletService.generateAddresses(
    walletId: wallet.id,
    count: 5,
    change: false
)

for (index, address) in addresses.enumerated() {
    print("Address \(index): \(address)")

    // Validate address format
    let isValid = try addressManager.validateAddress(address, network: wallet.network)
    assert(isValid, "Generated invalid address")
}
```

## ⚠️ Security Considerations

### Derivation Path Standards
- **BIP44**: `m/44'/coin'/account'/change/index` (Legacy)
- **BIP49**: `m/49'/coin'/account'/change/index` (SegWit wrapped)
- **BIP84**: `m/84'/coin'/account'/change/index` (Native SegWit)
- **BIP48**: `m/48'/coin'/account'/script'/change/index` (Multisig)

### Network-Specific Coin Types
- **Bitcoin Mainnet**: coin_type = 0
- **Bitcoin Testnet**: coin_type = 1
- Always use correct coin type for network

### Multisig Best Practices
- Use different device types for cosigners
- Geographic distribution of keys
- Regular key rotation policies
- Documented recovery procedures

## 🔄 Next Steps

- [Sending Transactions](./sending-transactions.md) - Transaction creation and signing
- [Hardware Wallets](./hardware-wallets.md) - Hardware device integration
- [Security Best Practices](./security-best-practices.md) - Advanced security measures