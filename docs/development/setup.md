# Development Environment Setup

## 🔧 Prerequisites

### Required Software
- **Xcode 15.0+** - iOS development environment
- **Swift 5.9+** - Programming language
- **iOS 17.0+ Simulator** - Testing environment
- **Git** - Version control
- **Command Line Tools** - Xcode command line tools

### Optional Tools
- **Charles Proxy** - Network debugging
- **Instruments** - Performance profiling
- **SF Symbols** - Apple's icon library
- **Paw/Postman** - API testing

## 📱 Development Setup

### 1. Clone Repository
```bash
git clone https://github.com/your-org/bitguard.git
cd bitguard/ios
```

### 2. Install Dependencies
```bash
# Resolve Swift Package Manager dependencies
swift package resolve

# Update to latest versions
swift package update
```

### 3. Configure Xcode Project
```bash
# Generate Xcode project (if needed)
swift package generate-xcodeproj

# Open in Xcode
open BitGuard.xcodeproj
```

### 4. Set Deployment Target
- Open project settings in Xcode
- Set iOS Deployment Target to 17.0
- Enable required capabilities:
  - Face ID/Touch ID usage
  - Bluetooth peripheral access
  - Network extensions

## 🏗️ Build Configuration

### Debug Configuration
```swift
// Debug builds include additional logging and validation
#if DEBUG
    print("Debug mode: Enhanced logging enabled")
    // Additional development features
#endif
```

### Release Configuration
```swift
// Production builds remove all debug code
#if !DEBUG
    // Production-only optimizations
    // No debug logging or development features
#endif
```

### Build Scripts
Create `Scripts/build.sh`:
```bash
#!/bin/bash
set -e

echo "🏗️ Building BitGuard..."

# Clean build
xcodebuild clean -scheme BitGuard

# Build for iOS
xcodebuild build \
    -scheme BitGuard \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
    -configuration Debug

echo "✅ Build completed successfully"
```

## 🧪 Testing Setup

### Test Configuration
```bash
# Run all tests
swift test

# Run specific test suites
swift test --filter SecurityTests
swift test --filter CryptographyTests
swift test --filter IntegrationTests

# Generate test coverage
swift test --enable-code-coverage
```

### Test Data Setup
```swift
// Create test data directory
let testDataPath = Bundle.module.path(forResource: "TestData", ofType: nil)

// Load test vectors
let testVectors = try JSONDecoder().decode(
    TestVectors.self,
    from: Data(contentsOf: testVectorsURL)
)
```

### Mock Services
```swift
// Mock hardware wallet for testing
class MockHardwareWallet: HardwareWalletProtocol {
    func getExtendedPublicKey(derivationPath: String) throws -> String {
        return "xpub6BosfCnifzxcFwrSzQiqu2DBVTshkCXacvNsWGYJVVhhawA7d4R5WSWGFNbi8Aw6ZRc1brxMyWMzG3DSSSSoekkudhUd9yLb6qx39T9nMdj"
    }

    func signTransaction(_ psbt: PartiallySignedTransaction) throws -> PartiallySignedTransaction {
        // Return mock-signed PSBT
        return psbt.addingMockSignature()
    }
}
```

## 🔐 Security Development

### Secure Coding Guidelines

#### 1. No Force Unwrapping
```swift
// ❌ Never do this
let value = optionalValue!

// ✅ Always use safe unwrapping
guard let value = optionalValue else {
    throw WalletError.invalidState("Expected value not found")
}
```

#### 2. Proper Error Handling
```swift
// ✅ Comprehensive error handling
func secureOperation() throws -> Result {
    do {
        let result = try riskyOperation()
        return result
    } catch CryptoError.insufficientEntropy {
        throw SecurityError.cryptographicFailure("Insufficient entropy")
    } catch {
        throw SecurityError.unexpectedError(error.localizedDescription)
    }
}
```

#### 3. Constant-Time Operations
```swift
// ✅ Prevent timing attacks
func constantTimeCompare(_ lhs: Data, _ rhs: Data) -> Bool {
    guard lhs.count == rhs.count else { return false }
    var result: UInt8 = 0
    for i in 0..<lhs.count {
        result |= lhs[i] ^ rhs[i]
    }
    return result == 0
}
```

### Security Testing
```bash
# Run security test suite
swift test --filter SecurityTests
swift test --filter PenetrationTests
swift test --filter AdvancedSecurityTests

# Validate perfect security score
swift test --filter PerfectSecurityScanner
```

## 📊 Performance Profiling

### Instruments Integration
1. Build with Release configuration
2. Product → Profile in Xcode
3. Select appropriate instrument:
   - **Time Profiler**: CPU usage analysis
   - **Allocations**: Memory usage tracking
   - **Leaks**: Memory leak detection
   - **Energy Log**: Battery usage analysis

### Performance Benchmarks
```swift
func benchmarkCryptographicOperations() {
    measure {
        let privateKey = try! P256.Signing.PrivateKey()
        let data = Data(repeating: 0x01, count: 32)
        let signature = try! privateKey.signature(for: data)
        _ = privateKey.publicKey.isValidSignature(signature, for: data)
    }
}
```

## 🔄 Git Workflow

### Branch Strategy
```bash
# Feature development
git checkout -b feature/new-feature
git commit -m "feat: add new feature"
git push origin feature/new-feature

# Bug fixes
git checkout -b fix/bug-description
git commit -m "fix: resolve bug in component"
git push origin fix/bug-description

# Security patches
git checkout -b security/vulnerability-fix
git commit -m "security: patch vulnerability"
git push origin security/vulnerability-fix
```

### Commit Standards
Follow Conventional Commits:
```bash
feat: add hardware wallet integration
fix: resolve memory leak in encryption
security: patch timing attack vulnerability
docs: update API documentation
test: add comprehensive security tests
refactor: optimize address generation
style: format code consistently
```

### Pre-commit Hooks
Create `.git/hooks/pre-commit`:
```bash
#!/bin/bash
# Run security tests before commit
swift test --filter SecurityTests
if [ $? -ne 0 ]; then
    echo "❌ Security tests failed. Commit aborted."
    exit 1
fi

# Run code formatting
swiftformat --config .swiftformat .

echo "✅ Pre-commit checks passed"
```

## 🐛 Debugging

### Debug Configuration
```swift
#if DEBUG
class DebugSecureEnclaveManager: SecureEnclaveManagerProtocol {
    // Debug implementation with additional logging
    func encryptBitcoinKey(_ key: Data) throws -> EncryptedKey {
        print("🔐 Debug: Encrypting Bitcoin key with Secure Enclave")
        return try super.encryptBitcoinKey(key)
    }
}
#endif
```

### Logging Setup
```swift
import os.log

extension OSLog {
    static let wallet = OSLog(subsystem: "com.bitguard.wallet", category: "wallet")
    static let security = OSLog(subsystem: "com.bitguard.security", category: "security")
    static let network = OSLog(subsystem: "com.bitguard.network", category: "network")
}

// Usage
os_log("Wallet created with ID: %@", log: .wallet, type: .info, walletId)
```

### Breakpoint Configuration
Xcode breakpoint actions:
1. **Condition**: `error != nil`
2. **Action**: `po error.localizedDescription`
3. **Continue**: After evaluating actions

## 🔧 IDE Configuration

### Xcode Settings
1. **Editor → Default Text Encoding**: UTF-8
2. **Text Editing → Display → Line numbers**: Enable
3. **Text Editing → Editing → Automatically trim whitespace**: Enable
4. **Source Control → Git → Prefer to rebase when pulling**: Enable

### Code Formatting
Create `.swiftformat`:
```
--swiftversion 5.9
--indent 4
--linebreaks lf
--maxwidth 120
--wraparguments before-first
--wrapcollections before-first
```

### Build Settings
- **Swift Compiler - Code Generation**:
  - Optimization Level (Debug): No Optimization [-Onone]
  - Optimization Level (Release): Optimize for Speed [-O]
- **Apple Clang - Code Generation**:
  - Enable Bitcode: No (for iOS apps)
- **Linking**:
  - Runpath Search Paths: @executable_path/Frameworks

## 📱 Device Testing

### Physical Device Setup
1. Connect iOS device via USB
2. Trust computer on device
3. Enable Developer Mode (iOS 16+)
4. Add Apple ID to Xcode accounts
5. Select development team

### Simulator Testing
```bash
# List available simulators
xcrun simctl list devices

# Boot specific simulator
xcrun simctl boot "iPhone 15 Pro"

# Install app on simulator
xcrun simctl install booted BitGuard.app
```

### Hardware Testing
Test with actual hardware wallets:
- Ledger Nano S/X/S Plus
- Coldcard Mk4
- Trezor (future support)

## 🚀 Deployment Preparation

### Archive Build
1. Product → Archive in Xcode
2. Validate app before distribution
3. Upload to App Store Connect
4. Submit for review

### TestFlight Distribution
1. Upload build to App Store Connect
2. Add external testers
3. Provide release notes
4. Submit for external testing review

### Enterprise Distribution
1. Configure enterprise provisioning profile
2. Build with enterprise certificate
3. Distribute via internal channels
4. Provide installation instructions