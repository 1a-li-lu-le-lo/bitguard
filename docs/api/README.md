# 🔧 BitGuard API Reference

Complete API documentation for BitGuard's secure Bitcoin wallet SDK.

## 📚 Table of Contents

- [Authentication](#-authentication)
- [Wallet Management](#-wallet-management)
- [Transaction Operations](#-transaction-operations)
- [Hardware Wallet Integration](#-hardware-wallet-integration)
- [Security Services](#-security-services)
- [Error Handling](#-error-handling)
- [Rate Limiting](#-rate-limiting)
- [Code Examples](#-code-examples)

## 🔐 Authentication

BitGuard uses multi-factor authentication combining biometric and device-based security.

### Biometric Authentication

```swift
import BitGuardKit
import LocalAuthentication

let secureEnclaveManager = ProductionSafeSecureEnclaveManager()

// Authenticate user with biometrics
do {
    let authenticated = try await secureEnclaveManager.authenticateUser()
    if authenticated {
        // Proceed with secure operations
    }
} catch SecurityError.biometricUnavailable {
    // Handle biometric not available
} catch SecurityError.userCancelled {
    // Handle user cancellation
}
```

### Security Context

```swift
let context = SecurityContext(
    operation: "transaction-signing",
    requestTime: Date(),
    biometricAuthentication: true
)

// Use context for sensitive operations
let keyMaterial = try productionSecurityManager.accessKeyMaterial(
    identifier: keyId,
    context: context
)
```

## 💼 Wallet Management

### CompleteWalletService

The primary interface for wallet operations.

#### Initialization

```swift
let walletService = CompleteWalletService(
    repository: WalletRepository(),
    secureEnclaveManager: ProductionSafeSecureEnclaveManager(),
    addressManager: ProperAddressManager(network: .mainnet),
    networkService: NetworkService(),
    hardwareWalletManager: HardwareWalletManager()
)
```

#### Create Wallet

```swift
// POST /api/wallets
func createWallet(_ request: CreateWalletRequest) async throws -> Wallet

let request = CreateWalletRequest(
    name: "My Secure Wallet",
    type: .multisig,
    config: MultisigConfiguration(
        requiredSignatures: 2,
        totalCosigners: 3,
        cosigners: cosigners,
        scriptType: .p2wsh
    ),
    network: .mainnet,
    includeDeviceKey: true,
    includePasskey: false,
    hardwareWallets: [],
    includeGuardianKey: false
)

let wallet = try await walletService.createWallet(request)
```

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `name` | String | ✅ | Wallet display name |
| `type` | WalletType | ✅ | `.standard` or `.multisig` |
| `config` | MultisigConfiguration | ✅ | Multisig parameters |
| `network` | BitcoinNetwork | ✅ | `.mainnet` or `.testnet` |
| `includeDeviceKey` | Bool | ❌ | Include Secure Enclave key |
| `includePasskey` | Bool | ❌ | Include WebAuthn passkey |
| `hardwareWallets` | [HardwareWalletInfo] | ❌ | Hardware wallet devices |
| `includeGuardianKey` | Bool | ❌ | Include guardian recovery key |

**Response:**

```swift
struct Wallet: Codable {
    let id: UUID
    let name: String
    let type: WalletType
    let multisigConfig: MultisigConfiguration
    let network: BitcoinNetwork
    let addresses: [BitcoinAddress]
    let createdAt: Date
    let lastSyncAt: Date?
}
```

#### Get Wallet

```swift
// GET /api/wallets/{id}
func getWallet(id: UUID) async throws -> Wallet

let wallet = try await walletService.getWallet(id: walletId)
```

#### List Wallets

```swift
// GET /api/wallets
func getWallets() async throws -> [Wallet]

let wallets = try await walletService.getWallets()
```

#### Import Wallet

```swift
// POST /api/wallets/import
func importWallet(_ request: ImportWalletRequest) async throws -> Wallet

let request = ImportWalletRequest(
    name: "Imported Wallet",
    importData: .json(configData),
    network: .mainnet
)

let wallet = try await walletService.importWallet(request)
```

#### Export Wallet

```swift
// GET /api/wallets/{id}/export
func exportWalletBackup(walletId: UUID) async throws -> Data

let backupData = try await walletService.exportWalletBackup(walletId: walletId)
```

### Address Management

#### Generate Receive Address

```swift
// POST /api/wallets/{id}/addresses
func generateReceiveAddress(walletId: UUID) async throws -> BitcoinAddress

let address = try await walletService.generateReceiveAddress(walletId: walletId)
```

**Response:**

```swift
struct BitcoinAddress: Codable {
    let walletId: UUID
    let address: String
    let type: AddressType
    let derivationPath: String
    let index: Int
    let isUsed: Bool
    let balance: Satoshi?
}
```

#### Get Wallet Addresses

```swift
// GET /api/wallets/{id}/addresses
func getAddresses(walletId: UUID) async throws -> [BitcoinAddress]

let addresses = try await walletService.getAddresses(walletId: walletId)
```

### Balance Management

#### Refresh Balance

```swift
// POST /api/wallets/{id}/balance/refresh
func refreshBalance(walletId: UUID) async throws -> Balance

let balance = try await walletService.refreshBalance(walletId: walletId)
```

**Response:**

```swift
struct Balance: Codable {
    let confirmed: Satoshi
    let unconfirmed: Satoshi
    let total: Satoshi

    var btc: Double { return total.btc }
}
```

## 💸 Transaction Operations

### Create Transaction

```swift
// POST /api/wallets/{id}/transactions
func createTransaction(_ request: CreateTransactionRequest) async throws -> Transaction

let request = CreateTransactionRequest(
    walletId: walletId,
    recipientAddress: "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t5",
    amount: Satoshi(btc: 0.1),
    feeRate: 10.0,
    memo: "Payment for services"
)

let transaction = try await walletService.createTransaction(request)
```

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `walletId` | UUID | ✅ | Source wallet ID |
| `recipientAddress` | String | ✅ | Bitcoin address |
| `amount` | Satoshi | ✅ | Amount to send |
| `feeRate` | Double | ✅ | Fee rate (sat/vB) |
| `memo` | String? | ❌ | Transaction memo |

### Sign Transaction

```swift
// POST /api/wallets/{id}/transactions/{txId}/sign
func signTransaction(walletId: UUID, transactionId: UUID) async throws -> Transaction

let signedTransaction = try await walletService.signTransaction(
    walletId: walletId,
    transactionId: transactionId
)
```

### Broadcast Transaction

```swift
// POST /api/wallets/{id}/transactions/{txId}/broadcast
func broadcastTransaction(walletId: UUID, transactionId: UUID) async throws -> String

let txid = try await walletService.broadcastTransaction(
    walletId: walletId,
    transactionId: transactionId
)
```

### Transaction History

```swift
// GET /api/wallets/{id}/transactions
func getTransactionHistory(walletId: UUID) async throws -> [Transaction]

let transactions = try await walletService.getTransactionHistory(walletId: walletId)
```

**Response:**

```swift
struct Transaction: Codable {
    let id: UUID
    let walletId: UUID
    let txid: String?
    let type: TransactionType
    let status: TransactionStatus
    let amount: Satoshi
    let fee: Satoshi?
    let recipientAddress: String?
    let confirmations: Int
    let blockHeight: Int?
    let timestamp: Date?
    let memo: String?
    let rawTransaction: String?
    let psbt: PSBT?
}
```

## 🔗 Hardware Wallet Integration

### HardwareWalletManager

#### Device Discovery

```swift
let hardwareManager = HardwareWalletManager()

// Start discovery for specific hardware wallet type
try await hardwareManager.startDiscovery(type: .ledger)

// Access discovered devices
let devices = hardwareManager.availableDevices
```

#### Connect to Device

```swift
// Connect to hardware wallet
let wallet = try await hardwareManager.connect(to: device)

// Check connection status
if wallet.isConnected {
    // Device ready for operations
}
```

### Ledger Integration

```swift
let device = HardwareDevice(
    type: .ledger,
    name: "Ledger Nano X",
    connectionType: .bluetooth,
    identifier: "ledger-device-id"
)

let ledgerWallet = LedgerWallet(device: device)

// Connect via Bluetooth
try await ledgerWallet.connect()

// Get public key
let publicKey = try await ledgerWallet.getPublicKey(path: "m/44'/0'/0'/0/0")

// Sign transaction
let signedPSBT = try await ledgerWallet.signTransaction(psbt, paths: derivationPaths)

// Get device info
let deviceInfo = try await ledgerWallet.getDeviceInfo()
```

### Coldcard Integration

```swift
let coldcardDevice = HardwareDevice(
    type: .coldcard,
    name: "Coldcard Mk4",
    connectionType: .qrCode,
    identifier: "coldcard-device-id"
)

let coldcard = ColdcardWallet(device: coldcardDevice)

// Generate QR code for PSBT
let qrData = try coldcard.generatePSBTQRCode(psbt)

// For large PSBTs, use animated QR codes
let animatedQRCodes = try coldcard.generateAnimatedQRCodes(largePSBT)
```

## 🛡️ Security Services

### ProductionSecurityManager

Advanced security features for production environments.

#### Generate Cryptographic Material

```swift
let securityManager = ProductionSecurityManager()

// Generate secure cryptographic material
let material = try securityManager.generateCryptographicMaterial(bitStrength: 256)

// Store securely
try securityManager.storeKeyMaterial(material, identifier: keyId)

// Access with authentication
let context = SecurityContext(...)
let retrievedMaterial = try securityManager.accessKeyMaterial(
    identifier: keyId,
    context: context
)
```

#### Perform Cryptographic Operations

```swift
let operation = CryptographicOperation<Data>(
    type: "sign-transaction",
    execute: { material in
        // Perform signing operation
        return try signData(data, with: material)
    }
)

let result = try securityManager.performCryptographicOperation(
    operation,
    with: cryptographicMaterial
)
```

#### Security Verification

```swift
// Perform formal security verification
let verificationResult = try securityManager.performFormalSecurityVerification()

print("Security Score: \(verificationResult.overallScore)")
print("CCSS Compliant: \(verificationResult.ccssCompliance)")
print("EAL Compliant: \(verificationResult.ealCompliance)")
```

#### Runtime Security Monitoring

```swift
// Start continuous security monitoring
securityManager.startRuntimeSecurityMonitoring()

// Listen for security alerts
NotificationCenter.default.addObserver(
    forName: .securityAlertTriggered,
    object: nil,
    queue: .main
) { notification in
    if let alert = notification.object as? SecurityAlert {
        handleSecurityAlert(alert)
    }
}
```

### ProductionSafeSecureEnclaveManager

Production-safe Secure Enclave operations.

#### Key Encryption/Decryption

```swift
let enclaveManager = ProductionSafeSecureEnclaveManager()

// Encrypt sensitive data
let bitcoinKey = "private-key-data".data(using: .utf8)!
let encrypted = try enclaveManager.encryptBitcoinKey(bitcoinKey)

// Decrypt when needed
let decrypted = try enclaveManager.decryptBitcoinKey(encrypted)
```

#### Memory Security

```swift
var sensitiveData = "SECRET_DATA".data(using: .utf8)!

// Secure memory clearing
enclaveManager.securelyZeroMemory(&sensitiveData)
// Data is now securely cleared

// Constant-time comparison
let data1 = Data([0x01, 0x02, 0x03])
let data2 = Data([0x01, 0x02, 0x03])
let isEqual = enclaveManager.constantTimeCompare(data1, data2)
```

## ⚠️ Error Handling

BitGuard uses comprehensive error handling with specific error types.

### Security Errors

```swift
enum SecurityError: LocalizedError {
    case invalidInput
    case oversizedInput
    case biometricUnavailable
    case userCancelled
    case authenticationFailed
    case keychainError(String)
    case insufficientEntropy
    case poorEntropyQuality
}
```

### Wallet Errors

```swift
enum WalletError: LocalizedError {
    case walletNotFound
    case invalidSeed
    case invalidConfiguration
    case insufficientBalance
    case networkError(String)
}
```

### Transaction Errors

```swift
enum TransactionError: LocalizedError {
    case insufficientFunds
    case invalidAddress
    case invalidAmount
    case networkError
    case invalidTransaction
    case signingFailed
}
```

### Hardware Wallet Errors

```swift
enum HardwareWalletError: LocalizedError {
    case connectionFailed(String)
    case deviceNotFound
    case deviceLocked
    case invalidResponse
    case userCancelled
    case firmwareOutdated
    case unsupportedOperation
}
```

### Error Handling Example

```swift
do {
    let wallet = try await walletService.createWallet(request)
} catch WalletError.invalidConfiguration {
    // Handle invalid configuration
    showError("Invalid wallet configuration")
} catch SecurityError.biometricUnavailable {
    // Handle biometric not available
    showError("Biometric authentication not available")
} catch let error as SecurityError {
    // Handle other security errors
    showError("Security error: \(error.localizedDescription)")
} catch {
    // Handle unexpected errors
    showError("Unexpected error: \(error.localizedDescription)")
}
```

## 🚦 Rate Limiting

BitGuard implements rate limiting to prevent abuse and enhance security.

### Rate Limits

| Endpoint | Limit | Window |
|----------|-------|--------|
| Create Wallet | 5 requests | 1 hour |
| Generate Address | 100 requests | 1 hour |
| Create Transaction | 50 requests | 1 hour |
| Sign Transaction | 20 requests | 1 hour |
| Hardware Wallet Operations | 10 requests | 1 minute |

### Rate Limit Headers

```
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1640995200
```

### Rate Limit Errors

```swift
// Rate limit exceeded
catch SecurityError.rateLimitExceeded {
    // Wait before retrying
    try await Task.sleep(nanoseconds: 60_000_000_000) // 60 seconds
    // Retry operation
}
```

## 📝 Code Examples

### Complete Wallet Creation Flow

```swift
import BitGuardKit

class WalletManager {
    let walletService: CompleteWalletService

    init() {
        self.walletService = CompleteWalletService(
            repository: WalletRepository(),
            secureEnclaveManager: ProductionSafeSecureEnclaveManager(),
            addressManager: ProperAddressManager(network: .mainnet),
            networkService: NetworkService()
        )
    }

    func createSecureWallet() async throws -> Wallet {
        // Create cosigners for multisig
        let cosigners = [
            WalletCosigner(
                name: "Device Key",
                publicKey: PublicKey(hex: "02...", xpub: "xpub...", derivationPath: "m/48'/0'/0'/2'"),
                keySource: .secureEnclave,
                fingerprint: "device123"
            ),
            WalletCosigner(
                name: "Hardware Wallet",
                publicKey: PublicKey(hex: "03...", xpub: "xpub...", derivationPath: "m/48'/0'/0'/2'"),
                keySource: .hardwareWallet,
                fingerprint: "ledger456"
            ),
            WalletCosigner(
                name: "Guardian Key",
                publicKey: PublicKey(hex: "04...", xpub: "xpub...", derivationPath: "m/48'/0'/0'/2'"),
                keySource: .guardian,
                fingerprint: "guard789"
            )
        ]

        // Configure multisig
        let config = MultisigConfiguration(
            requiredSignatures: 2,
            totalCosigners: 3,
            cosigners: cosigners,
            scriptType: .p2wsh
        )

        // Create wallet request
        let request = CreateWalletRequest(
            name: "Secure Multisig Wallet",
            type: .multisig,
            config: config,
            network: .mainnet,
            includeDeviceKey: true,
            includePasskey: false,
            hardwareWallets: [],
            includeGuardianKey: true
        )

        // Create wallet
        let wallet = try await walletService.createWallet(request)
        return wallet
    }
}
```

### Transaction Creation and Signing

```swift
class TransactionManager {
    let walletService: CompleteWalletService
    let hardwareManager: HardwareWalletManager

    func createAndSignTransaction(
        walletId: UUID,
        recipient: String,
        amount: Satoshi
    ) async throws -> String {

        // 1. Create transaction
        let txRequest = CreateTransactionRequest(
            walletId: walletId,
            recipientAddress: recipient,
            amount: amount,
            feeRate: 10.0,
            memo: "Secure payment"
        )

        let transaction = try await walletService.createTransaction(txRequest)

        // 2. Sign with device key (Secure Enclave)
        let deviceSignedTx = try await walletService.signTransaction(
            walletId: walletId,
            transactionId: transaction.id
        )

        // 3. Sign with hardware wallet
        let devices = hardwareManager.availableDevices
        guard let ledgerDevice = devices.first(where: { $0.type == .ledger }) else {
            throw HardwareWalletError.deviceNotFound
        }

        let ledgerWallet = try await hardwareManager.connect(to: ledgerDevice)
        let finalSignedPSBT = try await ledgerWallet.signTransaction(
            deviceSignedTx.psbt!,
            paths: ["m/48'/0'/0'/2'/0/0"]
        )

        // 4. Finalize and broadcast
        // Update transaction with final PSBT
        // Then broadcast
        let txid = try await walletService.broadcastTransaction(
            walletId: walletId,
            transactionId: transaction.id
        )

        return txid
    }
}
```

### Security Monitoring

```swift
class SecurityMonitor {
    let securityManager = ProductionSecurityManager()

    func setupSecurityMonitoring() {
        // Start runtime monitoring
        securityManager.startRuntimeSecurityMonitoring()

        // Listen for security events
        NotificationCenter.default.addObserver(
            forName: .securityAlertTriggered,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleSecurityAlert(notification)
        }
    }

    private func handleSecurityAlert(_ notification: Notification) {
        guard let alert = notification.object as? SecurityAlert else { return }

        switch alert {
        case .criticalThreat(let message):
            // Immediately disable sensitive operations
            disableWalletOperations()
            notifyUser("Critical security threat detected: \(message)")

        case .highThreat(let message):
            // Increase security measures
            requireAdditionalAuthentication()
            logSecurityIncident(message)

        case .mediumThreat(let message):
            // Log and monitor
            logSecurityEvent(message)
        }
    }

    func performSecurityVerification() async throws {
        let result = try securityManager.performFormalSecurityVerification()

        if result.overallScore < 95.0 {
            throw SecurityError.securityVerificationFailed
        }

        print("✅ Security verification passed: \(result.overallScore)/100")
        print("🔐 CCSS Compliant: \(result.ccssCompliance)")
        print("🛡️ EAL Compliant: \(result.ealCompliance)")
    }
}
```

## 🔧 Development Tools

### Testing API

```swift
// Test wallet creation
let testRequest = CreateWalletRequest(
    name: "Test Wallet",
    type: .standard,
    config: MultisigConfiguration(...),
    network: .testnet,
    includeDeviceKey: false // Skip for testing
)

let testWallet = try await walletService.createWallet(testRequest)

// Mock hardware wallet for testing
let mockDevice = HardwareDevice(
    type: .ledger,
    name: "Mock Ledger",
    connectionType: .bluetooth,
    identifier: "mock-device"
)

let mockWallet = MockLedgerWallet(device: mockDevice)
```

### Debugging

```swift
// Enable debug logging (development only)
#if DEBUG
import os.log

let logger = Logger(subsystem: "com.bitguard", category: "API")
logger.debug("Wallet operation: \(operation)")
#endif
```

## 📊 Status Codes

| Code | Status | Description |
|------|--------|-------------|
| 200 | Success | Operation completed successfully |
| 201 | Created | Resource created successfully |
| 400 | Bad Request | Invalid request parameters |
| 401 | Unauthorized | Authentication required |
| 403 | Forbidden | Insufficient permissions |
| 404 | Not Found | Resource not found |
| 409 | Conflict | Resource already exists |
| 429 | Too Many Requests | Rate limit exceeded |
| 500 | Internal Server Error | Server error |

---

## 📚 Related Documentation

- **[User Guides](../guides/README.md)** - User-friendly documentation
- **[Architecture](../architecture/README.md)** - System design overview
- **[Security](../security/README.md)** - Security documentation
- **[Development](../development/README.md)** - Development setup

---

**📚 Documentation created: `/docs/api/README.md`**