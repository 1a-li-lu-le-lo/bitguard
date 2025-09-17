# ADR-003: Key Management and Recovery Strategy

## Status
Accepted

## Context
Traditional Bitcoin wallets rely on mnemonic seed phrases for backup, which users often lose, store insecurely, or fall victim to phishing. We need a more user-friendly yet secure approach leveraging modern iOS capabilities.

## Decision
Replace traditional seed phrases with a combination of device-secured keys, Apple Passkeys, and optional guardian services for recovery.

### Key Lifecycle Management

```mermaid
stateDiagram-v2
    [*] --> KeyGeneration
    KeyGeneration --> ActiveUse
    ActiveUse --> KeyRotation : Compromise Detected
    ActiveUse --> Recovery : Device Lost
    KeyRotation --> ActiveUse : New Keys Active
    Recovery --> ActiveUse : Keys Recovered
    ActiveUse --> [*] : Wallet Closed
```

## Key Storage Architecture

### 1. Primary Storage Mechanisms

| Storage Type | Key Type | Backup Method | Recovery Method |
|-------------|----------|---------------|-----------------|
| Secure Enclave | secp256k1 (encrypted) | Cannot backup | Replace key |
| iCloud Keychain | Passkey (P-256) | Automatic E2E | Apple ID + 2FA |
| Hardware Wallet | secp256k1 | Device seed | Device recovery |
| Guardian Service | secp256k1 (encrypted) | HSM redundancy | User auth + delay |

### 2. Backup Strategies

#### No Seed Phrase Required (Default)
```swift
struct WalletBackup {
    let walletId: UUID
    let configuration: MultisigConfig
    let publicKeys: [PublicKey]
    let creationDate: Date

    // Encrypted with user's passkey
    let encryptedMetadata: Data
}
```

#### Optional Traditional Backup
- Encrypted BIP39 mnemonic export
- Shamir's Secret Sharing (SLIP39)
- Encrypted JSON wallet file

### 3. Recovery Scenarios

#### Scenario A: Lost iPhone
```
Required: 2 of 3 keys remain
1. Sign in to new iPhone with Apple ID
2. Passkey syncs via iCloud Keychain
3. Connect hardware wallet (if used)
4. Reconstruct multisig wallet
5. Transfer funds to new wallet with new device key
```

#### Scenario B: Hardware Wallet Failure
```
Required: Device key + Passkey/Guardian
1. Remove failed hardware wallet from config
2. Generate new key (hardware or software)
3. Create new multisig with remaining keys
4. Transfer funds to new wallet
```

#### Scenario C: Apple ID Compromised
```
Required: Device key + Hardware/Guardian
1. Secure Apple ID (change password, 2FA)
2. Rotate passkey
3. Continue using device + hardware keys
4. Optional: Create new wallet configuration
```

## Implementation Details

### Key Rotation Protocol

```swift
protocol KeyRotation {
    func initiateRotation(compromisedKey: Cosigner) async throws
    func generateReplacementKey(type: KeyType) async throws -> Cosigner
    func createMigrationTransaction(from: Wallet, to: Wallet) -> Transaction
    func completeRotation() async throws
}
```

### Recovery Service Architecture

```swift
class RecoveryService {
    // Guardian key recovery with time delay
    func requestRecovery(walletId: UUID, proof: AuthProof) async throws -> RecoverySession

    // Multi-factor authentication required
    func authenticateRecovery(session: RecoverySession,
                             factors: [AuthFactor]) async throws

    // Time-delayed signing (24-48 hours)
    func signRecoveryTransaction(session: RecoverySession,
                                psbt: PSBT) async throws -> Signature
}
```

### Secure Key Deletion

```swift
extension SecureEnclaveManager {
    func securelyDeleteKey(_ key: SecKey) {
        // Overwrite key material
        SecItemDelete(/* key reference */)

        // Clear from memory
        autoreleasepool {
            // Force memory cleanup
        }

        // Verify deletion
        assert(!keyExists(key))
    }
}
```

## Recovery User Experience

### Setup Phase
1. **Wallet Creation Wizard**
   - Explain multisig concept simply
   - Guide through key setup
   - No seed phrase to write down

2. **Recovery Drill**
   - Simulate device loss
   - Practice recovery flow
   - Verify user understanding

### Recovery Phase
1. **Guided Recovery**
   - Detect available keys
   - Show clear next steps
   - Estimate time to recovery

2. **Emergency Options**
   - Contact guardian service
   - Hardware wallet recovery
   - Time-locked inheritance

## Security Considerations

### Threat Model
| Threat | Mitigation |
|--------|------------|
| Device theft | Biometric lock + remote wipe |
| Phishing | No seed phrase to steal |
| Key compromise | Multisig threshold protection |
| Service shutdown | User holds majority keys |
| Coercion | Duress wallet option |

### Best Practices
1. **Defense in Depth**
   - Multiple independent key storage mechanisms
   - No single point of failure
   - Time delays for sensitive operations

2. **User Education**
   - Clear security indicators
   - Regular recovery drills
   - Security tips and warnings

3. **Monitoring**
   - Unusual access patterns
   - Failed authentication attempts
   - Key usage analytics

## Consequences

### Positive
- No seed phrases to lose or secure
- Seamless recovery via existing Apple ecosystem
- Multiple recovery paths available
- User-friendly without sacrificing security

### Negative
- Dependency on Apple infrastructure for passkeys
- Complex recovery coordination
- User education required for multisig concept
- Cannot recover if threshold keys lost

## Migration Strategy

For users migrating from traditional wallets:
1. Import existing seed (temporary)
2. Create new multisig configuration
3. Transfer funds to new multisig
4. Securely delete old seed

## References
- [Apple Passkeys Documentation](https://developer.apple.com/passkeys/)
- [WebAuthn Specification](https://www.w3.org/TR/webauthn-2/)
- [SLIP39 - Shamir's Secret Sharing](https://github.com/satoshilabs/slips/blob/master/slip-0039.md)