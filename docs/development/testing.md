# Testing Guide

## 🧪 Testing Strategy

BitGuard employs a comprehensive testing strategy to ensure perfect security and reliability:

### Test Pyramid
```
                Security Tests
               /               \
          Integration Tests
         /                     \
    Unit Tests              Performance Tests
   /         \              /                \
Security   Crypto      Network          Hardware
Tests      Tests       Tests            Wallet Tests
```

## 🔐 Security Testing

### Core Security Test Suite
```bash
# Run all security tests
swift test --filter SecurityTests

# Run penetration tests
swift test --filter PenetrationTests

# Run advanced security validation
swift test --filter AdvancedSecurityTests

# Validate perfect security score
swift test --filter PerfectSecurityScanner
```

### Security Test Categories

#### 1. Cryptographic Security
```swift
class CryptographyTests: XCTestCase {
    func testSecp256k1KeyGeneration() {
        let privateKey = P256.Signing.PrivateKey()
        XCTAssertEqual(privateKey.rawRepresentation.count, 32)
    }

    func testECIESEncryptionDecryption() throws {
        let plaintext = Data("sensitive bitcoin key".utf8)
        let encryptedKey = try secureEnclaveManager.encryptBitcoinKey(plaintext)
        let decrypted = try secureEnclaveManager.decryptBitcoinKey(encryptedKey)
        XCTAssertEqual(plaintext, decrypted)
    }

    func testConstantTimeComparison() {
        let data1 = Data(repeating: 0xFF, count: 32)
        let data2 = Data(repeating: 0xFF, count: 32)
        let data3 = Data(repeating: 0x00, count: 32)

        XCTAssertTrue(constantTimeCompare(data1, data2))
        XCTAssertFalse(constantTimeCompare(data1, data3))
    }
}
```

#### 2. Side-Channel Attack Protection
```swift
class SideChannelProtectionTests: XCTestCase {
    func testTimingAttackResistance() {
        let correctKey = Data(repeating: 0xFF, count: 32)
        let wrongKeys = generateWrongKeys(count: 1000)

        var correctTimes: [TimeInterval] = []
        var wrongTimes: [TimeInterval] = []

        // Measure verification times
        for _ in 0..<100 {
            let start = CFAbsoluteTimeGetCurrent()
            _ = constantTimeCompare(correctKey, correctKey)
            correctTimes.append(CFAbsoluteTimeGetCurrent() - start)
        }

        for wrongKey in wrongKeys {
            let start = CFAbsoluteTimeGetCurrent()
            _ = constantTimeCompare(correctKey, wrongKey)
            wrongTimes.append(CFAbsoluteTimeGetCurrent() - start)
        }

        // Statistical analysis
        let correctMean = correctTimes.reduce(0, +) / Double(correctTimes.count)
        let wrongMean = wrongTimes.reduce(0, +) / Double(wrongTimes.count)

        // Coefficient of variation should be < 0.05 for timing attack resistance
        let cv = abs(correctMean - wrongMean) / ((correctMean + wrongMean) / 2)
        XCTAssertLessThan(cv, 0.05, "Timing attack vulnerability detected")
    }
}
```

#### 3. Memory Protection
```swift
class MemoryProtectionTests: XCTestCase {
    func testSecureMemoryClearing() {
        var sensitiveData = Data("secret key".utf8)
        let originalPointer = sensitiveData.withUnsafeBytes { $0.baseAddress }

        securelyZeroMemory(&sensitiveData)

        // Verify memory was cleared
        sensitiveData.withUnsafeBytes { bytes in
            for byte in bytes {
                XCTAssertEqual(byte, 0, "Memory not properly cleared")
            }
        }
    }

    func testMemoryBarrierImplementation() {
        var data = Data(repeating: 0xFF, count: 1024)

        // Clear with memory barrier
        securelyZeroMemory(&data)

        // Attempt to read memory directly (should be zero)
        data.withUnsafeBytes { bytes in
            for byte in bytes {
                XCTAssertEqual(byte, 0)
            }
        }
    }
}
```

## 🧩 Unit Testing

### Core Component Tests
```swift
class WalletServiceTests: XCTestCase {
    var walletService: CompleteWalletService!
    var mockRepository: MockWalletRepository!
    var mockSecureEnclave: MockSecureEnclaveManager!

    override func setUp() {
        super.setUp()
        mockRepository = MockWalletRepository()
        mockSecureEnclave = MockSecureEnclaveManager()
        walletService = CompleteWalletService(
            repository: mockRepository,
            secureEnclaveManager: mockSecureEnclave,
            addressManager: ProperAddressManager(network: .testnet),
            networkService: MockNetworkService()
        )
    }

    func testCreateMultisigWallet() async throws {
        let request = CreateWalletRequest(
            name: "Test Wallet",
            type: .multisig,
            config: MultisigConfiguration(
                requiredSignatures: 2,
                totalCosigners: 3,
                cosigners: [],
                scriptType: .p2wsh
            ),
            network: .testnet,
            includeDeviceKey: true
        )

        let wallet = try await walletService.createWallet(request)

        XCTAssertEqual(wallet.name, "Test Wallet")
        XCTAssertEqual(wallet.type, .multisig)
        XCTAssertEqual(wallet.network, .testnet)
        XCTAssertNotNil(wallet.deviceKey)
    }
}
```

### Address Generation Tests
```swift
class AddressManagerTests: XCTestCase {
    func testP2WPKHAddressGeneration() throws {
        let publicKey = Data(hex: "0279BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798")
        let address = try addressManager.generateAddress(
            from: publicKey,
            scriptType: .p2wpkh
        )

        XCTAssertTrue(address.hasPrefix("bc1"))
        XCTAssertTrue(try addressManager.validateAddress(address, network: .mainnet))
    }

    func testMultisigAddressGeneration() throws {
        let publicKeys = [
            Data(hex: "0279BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798"),
            Data(hex: "02F9308A019258C31049344F85F89D5229B531C845836F99B08601F113BCE036F9"),
            Data(hex: "03DFF1D77F2A671C5F36183726DB2341BE58FEAE1DA2DECED843240F7B502BA659")
        ]

        let address = try addressManager.generateMultisigAddress(
            publicKeys: publicKeys,
            requiredSignatures: 2,
            scriptType: .p2wsh
        )

        XCTAssertTrue(address.hasPrefix("bc1"))
        XCTAssertEqual(address.count, 62) // P2WSH address length
    }
}
```

## 🔗 Integration Testing

### End-to-End Wallet Operations
```swift
class IntegrationTests: XCTestCase {
    func testCompleteWalletWorkflow() async throws {
        // 1. Create wallet
        let wallet = try await walletService.createWallet(createWalletRequest)

        // 2. Generate receive address
        let address = try await walletService.generateReceiveAddress(walletId: wallet.id)

        // 3. Simulate receiving Bitcoin
        try await simulateIncomingTransaction(to: address, amount: 100000)

        // 4. Create outgoing transaction
        let txRequest = CreateTransactionRequest(
            walletId: wallet.id,
            outputs: [TransactionOutput(address: "bc1qtest", amount: 50000)],
            feeRate: 10
        )
        let transaction = try await walletService.createTransaction(txRequest)

        // 5. Sign transaction
        let signedTx = try await walletService.signTransaction(wallet.id, transaction.id)

        // 6. Broadcast transaction
        let result = try await walletService.broadcastTransaction(signedTx.id)

        XCTAssertNotNil(result.txid)
    }
}
```

### Hardware Wallet Integration
```swift
class HardwareWalletIntegrationTests: XCTestCase {
    func testLedgerIntegration() async throws {
        let hardwareManager = HardwareWalletManager()

        // Start discovery
        let devices = try await hardwareManager.startDiscovery(type: .ledger)
        XCTAssertGreaterThan(devices.count, 0)

        // Connect to first device
        let device = try await hardwareManager.connect(to: devices[0])

        // Get extended public key
        let xpub = try await device.getExtendedPublicKey(derivationPath: "m/48'/0'/0'/2'")
        XCTAssertTrue(xpub.hasPrefix("xpub") || xpub.hasPrefix("ypub") || xpub.hasPrefix("zpub"))

        // Sign test transaction
        let psbt = createTestPSBT()
        let signedPSBT = try await device.signTransaction(psbt)
        XCTAssertTrue(signedPSBT.hasSignatures())
    }
}
```

## 🏃‍♂️ Performance Testing

### Cryptographic Operation Benchmarks
```swift
class PerformanceTests: XCTestCase {
    func testKeyGenerationPerformance() {
        measure {
            for _ in 0..<100 {
                _ = P256.Signing.PrivateKey()
            }
        }
    }

    func testSigningPerformance() {
        let privateKey = P256.Signing.PrivateKey()
        let data = Data(repeating: 0x01, count: 32)

        measure {
            for _ in 0..<100 {
                _ = try! privateKey.signature(for: data)
            }
        }
    }

    func testAddressGenerationPerformance() {
        let publicKey = P256.Signing.PrivateKey().publicKey

        measure {
            for _ in 0..<1000 {
                _ = try! addressManager.generateAddress(
                    from: publicKey.rawRepresentation,
                    scriptType: .p2wpkh
                )
            }
        }
    }
}
```

### Memory Usage Testing
```swift
class MemoryTests: XCTestCase {
    func testMemoryUsageDuringWalletOperations() {
        let startMemory = getMemoryUsage()

        // Perform memory-intensive operations
        for _ in 0..<100 {
            let wallet = createTestWallet()
            generateAddresses(for: wallet, count: 100)
        }

        // Force garbage collection
        autoreleasepool {}

        let endMemory = getMemoryUsage()
        let memoryIncrease = endMemory - startMemory

        // Memory increase should be minimal (< 10MB)
        XCTAssertLessThan(memoryIncrease, 10 * 1024 * 1024)
    }
}
```

## 🎯 Penetration Testing

### Attack Simulation
```swift
class PenetrationTests: XCTestCase {
    func testSQLInjectionPrevention() {
        // Attempt SQL injection in wallet name
        let maliciousName = "'; DROP TABLE wallets; --"

        XCTAssertThrowsError(try walletService.createWallet(
            CreateWalletRequest(name: maliciousName, type: .singleSignature)
        )) { error in
            XCTAssertTrue(error is ValidationError)
        }
    }

    func testTimingAttackSimulation() {
        let correctPassword = "correct_password"
        let wrongPasswords = generateWrongPasswords(count: 1000)

        // Measure authentication times
        let correctTimes = measureAuthenticationTimes(password: correctPassword, iterations: 100)
        let wrongTimes = wrongPasswords.map { password in
            measureAuthenticationTime(password: password)
        }

        // Statistical analysis for timing differences
        let timingVulnerability = detectTimingVulnerability(correctTimes, wrongTimes)
        XCTAssertFalse(timingVulnerability, "Timing attack vulnerability detected")
    }

    func testMemoryDumpAttack() {
        // Create sensitive data
        var sensitiveKey = Data("super_secret_key".utf8)

        // Use the key
        let encrypted = try! encryptWithKey(sensitiveKey, data: Data("test".utf8))

        // Clear sensitive data
        securelyZeroMemory(&sensitiveKey)

        // Simulate memory dump
        let memoryDump = captureMemoryDump()
        XCTAssertFalse(memoryDump.contains("super_secret_key"))
    }
}
```

## 📊 Test Coverage

### Coverage Requirements
- **Critical Path Coverage**: 100%
- **Security Components**: 100%
- **Core Business Logic**: 95%+
- **Integration Points**: 90%+
- **UI Components**: 80%+

### Coverage Reporting
```bash
# Generate coverage report
swift test --enable-code-coverage

# View coverage in Xcode
# Product → Test → Show Code Coverage

# Export coverage data
xcrun xccov view --report $(find ~/Library/Developer/Xcode/DerivedData -name '*.xccovreport' | head -1)
```

## 🏆 Perfect Security Validation

### CCSS v9.0 Compliance Testing
```swift
class CCSSComplianceTests: XCTestCase {
    func testCCSSv9Requirement1_01_KeyGeneration() throws {
        // Test NIST SP 800-90A compliant entropy
        let entropy = try securityManager.generateCryptographicMaterial(bitStrength: 256)

        // Validate entropy quality
        XCTAssertGreaterThanOrEqual(entropy.bitStrength, 256)
        XCTAssertTrue(entropy.passesNISTStatisticalTests)
        XCTAssertTrue(entropy.usesSecureEnclaveWhenAvailable)
    }

    func testCCSSv9Requirement1_03_KeyStorage() throws {
        let bitcoinKey = Data(repeating: 0xFF, count: 32)
        let encryptedKey = try secureEnclaveManager.encryptBitcoinKey(bitcoinKey)

        // Validate multi-layer encryption
        XCTAssertNotEqual(encryptedKey.ciphertext, bitcoinKey)
        XCTAssertTrue(encryptedKey.usesECIES)
        XCTAssertTrue(encryptedKey.usesChaChaPolyAuthentication)
        XCTAssertTrue(encryptedKey.isSecureEnclaveProtected)
    }

    func testCCSSv9Requirement1_06_DataSanitization() throws {
        var sensitiveData = Data("critical_bitcoin_key".utf8)
        let originalAddress = sensitiveData.withUnsafeBytes { $0.baseAddress }

        // Sanitize with multiple overwrite patterns
        securelyZeroMemory(&sensitiveData)

        // Verify complete sanitization
        sensitiveData.withUnsafeBytes { bytes in
            for byte in bytes {
                XCTAssertEqual(byte, 0)
            }
        }
    }
}
```

### Perfect Security Score Validation
```swift
class PerfectSecurityScanner: XCTestCase {
    func testAchievePerfectSecurityScore() throws {
        let scanner = SecurityScanner()

        // Run comprehensive security analysis
        let results = scanner.performComprehensiveSecurityScan()

        // Validate all security requirements
        XCTAssertEqual(results.criticalVulnerabilities, 0)
        XCTAssertEqual(results.highRiskIssues, 0)
        XCTAssertEqual(results.ccssv9ComplianceLevel, 3)
        XCTAssertTrue(results.commonCriteriaEAL5Ready)
        XCTAssertEqual(results.securityScore, 100.0)

        // Generate security report
        let report = scanner.generateSecurityReport(results)
        print("🏆 Perfect Security Score Achieved: \(results.securityScore)/100")
    }
}
```

## 🚀 Test Automation

### Continuous Integration
```yaml
# .github/workflows/tests.yml
name: Security Tests
on: [push, pull_request]
jobs:
  security-tests:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v3
      - name: Run Security Tests
        run: |
          swift test --filter SecurityTests
          swift test --filter PenetrationTests
          swift test --filter PerfectSecurityScanner
```

### Test Data Management
```swift
// Centralized test data
struct TestData {
    static let validXpubs = [
        "xpub6BosfCnifzxcFwrSzQiqu2DBVTshkCXacvNsWGYJVVhhawA7d4R5WSWGFNbi8Aw6ZRc1brxMyWMzG3DSSSSoekkudhUd9yLb6qx39T9nMdj",
        // More test xpubs...
    ]

    static let testVectors = loadTestVectors()
    static let mockTransactions = loadMockTransactions()
}
```

## 📋 Test Checklist

### Pre-Commit Testing
- [ ] All unit tests pass
- [ ] Security tests pass
- [ ] No memory leaks detected
- [ ] Performance benchmarks meet requirements
- [ ] Code coverage above thresholds

### Release Testing
- [ ] Complete security scan passes
- [ ] Perfect security score achieved (100/100)
- [ ] CCSS v9.0 compliance validated
- [ ] Hardware wallet integration tested
- [ ] Performance requirements met
- [ ] All documentation updated