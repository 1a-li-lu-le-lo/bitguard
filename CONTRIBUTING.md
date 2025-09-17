# Contributing to BitGuard

First off, thank you for considering contributing to BitGuard! It's people like you that make BitGuard a secure and reliable Bitcoin wallet for iOS users.

## 🔐 Security First

BitGuard is a security-critical application handling users' Bitcoin. All contributions must prioritize security above all else.

### Security Issues

If you discover a security vulnerability, please **DO NOT** open a public issue. Instead:

1. Email security@bitguard.io with details
2. Include steps to reproduce if possible
3. Allow 48 hours for initial response
4. We offer bug bounties for valid security issues

## 📋 Before You Begin

### Prerequisites

- Xcode 15.0 or later
- iOS 17.0+ SDK
- Swift 5.9+
- Git with GPG signing configured
- Understanding of Bitcoin and multisig concepts

### Development Setup

1. Fork the repository
2. Clone your fork:
   ```bash
   git clone https://github.com/YOUR-USERNAME/bitguard.git
   cd bitguard
   ```

3. Add upstream remote:
   ```bash
   git remote add upstream https://github.com/bitguard/bitguard.git
   ```

4. Install dependencies:
   ```bash
   cd ios
   swift package resolve
   ```

5. Open in Xcode:
   ```bash
   open BitGuard.xcodeproj
   ```

## 🌲 Branching Strategy

We use GitFlow with the following branches:

- `main` - Production-ready code
- `develop` - Integration branch for features
- `feature/*` - Feature development
- `release/*` - Release preparation
- `hotfix/*` - Emergency production fixes

### Creating a Feature Branch

```bash
git checkout develop
git pull upstream develop
git checkout -b feature/your-feature-name
```

## 💻 Development Guidelines

### Code Style

We follow the [Swift Style Guide](https://google.github.io/swift/) with some modifications:

- Line length: 120 characters
- Indentation: 4 spaces
- Use `// MARK: -` comments to organize code
- Prefer `let` over `var` when possible
- Use meaningful variable names

### SwiftLint

We use SwiftLint to enforce code style. Run before committing:

```bash
swiftlint
```

### Architecture

Follow Clean Architecture principles:

```
Presentation Layer (SwiftUI/UIKit)
    ↓
Domain Layer (Business Logic)
    ↓
Data Layer (Repositories)
    ↓
Infrastructure Layer (External Services)
```

### Security Requirements

All code must:

1. **Never log sensitive data** (keys, seeds, passwords)
2. **Use Secure Enclave** for key operations when possible
3. **Validate all inputs** thoroughly
4. **Handle errors gracefully** without exposing internals
5. **Use secure communication** (TLS 1.3+, certificate pinning)
6. **Clear sensitive memory** after use

Example:
```swift
func processPrivateKey(_ key: Data) {
    defer {
        // Always clear sensitive data
        key.withUnsafeMutableBytes { bytes in
            memset(bytes.baseAddress, 0, bytes.count)
        }
    }
    // Process key...
}
```

## ✅ Testing

### Test Requirements

- All new features must include tests
- Maintain >80% code coverage
- Include unit, integration, and UI tests
- Test error cases and edge conditions

### Running Tests

```bash
# Unit tests
xcodebuild test -scheme BitGuard -destination 'platform=iOS Simulator,name=iPhone 15'

# All tests including UI
./scripts/run-all-tests.sh
```

### Writing Tests

```swift
class WalletTests: XCTestCase {
    func testMultisigCreation() {
        // Given
        let config = MultisigConfig(m: 2, n: 3)

        // When
        let wallet = Wallet(config: config)

        // Then
        XCTAssertEqual(wallet.requiredSignatures, 2)
        XCTAssertEqual(wallet.totalCosigners, 3)
    }
}
```

## 📝 Documentation

### Code Documentation

Use Swift documentation comments:

```swift
/// Generates a multisig Bitcoin address
/// - Parameters:
///   - config: The multisig configuration
///   - network: Bitcoin network (mainnet/testnet)
/// - Returns: A valid Bitcoin address
/// - Throws: `MultisigError` if configuration is invalid
func generateAddress(config: MultisigConfig, network: Network) throws -> String {
    // Implementation
}
```

### Architecture Decision Records (ADRs)

For significant changes, create an ADR in `docs/architecture/`:

```markdown
# ADR-XXX: Title

## Status
Proposed/Accepted/Deprecated

## Context
Why we need this decision...

## Decision
What we're doing...

## Consequences
What happens as a result...
```

## 🔄 Pull Request Process

### Before Submitting

1. **Test thoroughly** - All tests must pass
2. **Update documentation** - Include relevant docs
3. **Check security** - Review security checklist
4. **Lint your code** - Run SwiftLint
5. **Sign your commits** - Use GPG signing

### PR Template

```markdown
## Description
Brief description of changes

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Breaking change
- [ ] Documentation update

## Security Checklist
- [ ] No sensitive data logged
- [ ] Input validation added
- [ ] Error handling implemented
- [ ] Memory cleared after use

## Testing
- [ ] Unit tests pass
- [ ] Integration tests pass
- [ ] Manual testing completed

## Screenshots
If applicable, add screenshots

## Related Issues
Fixes #(issue number)
```

### Review Process

1. Create PR against `develop` branch
2. Automated CI/CD runs
3. Code review by 2+ maintainers
4. Security review for critical changes
5. Merge after approval

## 🎯 What to Work On

### Good First Issues

Look for issues tagged with `good first issue`:
- Documentation improvements
- Test coverage increases
- UI/UX enhancements
- Translation updates

### Priority Areas

1. **Security**: Audit findings, threat mitigation
2. **Hardware Wallets**: New device support
3. **Performance**: Optimization, reducing memory usage
4. **User Experience**: Onboarding, error messages
5. **Testing**: Coverage, edge cases

## 🚫 What Not to Do

### Avoid

- **Reinventing cryptography** - Use established libraries
- **Storing secrets in code** - Use Keychain/Secure Enclave
- **Blocking the main thread** - Use async/await
- **Force unwrapping** - Handle optionals safely
- **Print statements** - Use proper logging

### Never

- Commit API keys or secrets
- Disable security features "temporarily"
- Copy-paste security-critical code
- Ignore compiler warnings
- Skip tests to "save time"

## 📚 Resources

### Learn About

- [Bitcoin Developer Guide](https://developer.bitcoin.org/devguide/)
- [BIP Standards](https://github.com/bitcoin/bips)
- [iOS Security Guide](https://www.apple.com/business/docs/site/iOS_Security_Guide.pdf)
- [OWASP Mobile Security](https://owasp.org/www-project-mobile-security/)

### Tools

- [Xcode](https://developer.apple.com/xcode/)
- [SwiftLint](https://github.com/realm/SwiftLint)
- [Swift Package Manager](https://swift.org/package-manager/)
- [Git GPG Signing](https://docs.github.com/en/authentication/managing-commit-signature-verification)

## 🤝 Community

### Communication Channels

- **Discord**: [discord.gg/bitguard](https://discord.gg/bitguard)
- **GitHub Discussions**: For feature requests and questions
- **Twitter**: [@BitGuardWallet](https://twitter.com/BitGuardWallet)

### Code of Conduct

We follow the [Contributor Covenant](https://www.contributor-covenant.org/). Please:

- Be respectful and inclusive
- Welcome newcomers
- Focus on constructive criticism
- Respect differing opinions
- Show empathy

## 📄 License

By contributing, you agree that your contributions will be licensed under the MIT License.

## 🙏 Recognition

Contributors are recognized in:
- [CONTRIBUTORS.md](CONTRIBUTORS.md)
- Release notes
- Annual contributor report

Thank you for making BitGuard better and more secure! 🔐