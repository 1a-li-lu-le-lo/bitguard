# ADR-001: Secure Enclave Key Management Strategy

## Status
Accepted

## Context
The iOS Secure Enclave provides hardware-backed key storage and cryptographic operations, but it only supports the NIST P-256 (secp256r1) curve, while Bitcoin requires secp256k1. We need a strategy to leverage Secure Enclave security while maintaining Bitcoin compatibility.

## Decision
We will use the Secure Enclave P-256 key as a Key Encryption Key (KEK) to protect the actual Bitcoin secp256k1 private keys stored in the iOS Keychain.

### Implementation Details

1. **Key Hierarchy**:
   ```
   Secure Enclave (P-256) KEK
   └── Encrypts → Bitcoin Private Key (secp256k1)
       └── Stored in → iOS Keychain (encrypted)
   ```

2. **Key Generation Process**:
   - Generate P-256 key pair in Secure Enclave (non-extractable)
   - Generate Bitcoin secp256k1 key pair in memory
   - Encrypt secp256k1 private key using P-256 public key
   - Store encrypted key in iOS Keychain with biometric access control
   - Wipe secp256k1 key from memory

3. **Transaction Signing Process**:
   - User initiates transaction
   - Prompt for Face ID/Touch ID authentication
   - Secure Enclave decrypts secp256k1 key (stays in memory briefly)
   - Sign Bitcoin transaction
   - Immediately wipe key from memory

## Consequences

### Positive
- Hardware-level protection for key material
- Keys never exist unencrypted on disk
- Biometric authentication required for access
- Compatible with standard Bitcoin cryptography
- Keys protected even if iOS is compromised

### Negative
- Additional encryption/decryption overhead
- Cannot use Secure Enclave for direct Bitcoin signing
- Requires careful memory management to prevent key leakage
- Device-specific keys (cannot be backed up directly)

## Alternatives Considered

1. **Direct P-256 Usage**: Implement custom Bitcoin scripts for P-256 verification
   - Rejected: Non-standard, limited ecosystem support

2. **Software-Only Keys**: Store keys encrypted with password
   - Rejected: Weaker security, vulnerable to malware

3. **Wait for secp256k1 Support**: Delay until Apple adds support
   - Rejected: No timeline for implementation

## Security Considerations

- Keys must be wiped from memory immediately after use
- Use `SecKeyAlgorithm.eciesEncryptionCofactorX963SHA256AESGCM` for encryption
- Set `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` for Keychain items
- Implement jailbreak detection to prevent Secure Enclave bypass
- Use runtime application self-protection (RASP) techniques

## References
- [Apple Secure Enclave Documentation](https://support.apple.com/guide/security/secure-enclave-sec59b0b31ff/web)
- [iOS Security Guide](https://www.apple.com/business/docs/site/iOS_Security_Guide.pdf)
- [CryptoKit Documentation](https://developer.apple.com/documentation/cryptokit)