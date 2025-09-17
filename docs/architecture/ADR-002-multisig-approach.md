# ADR-002: Multi-Signature Architecture

## Status
Accepted

## Context
Multi-signature (multisig) wallets require M-of-N keys to authorize transactions, providing resilience against key loss and theft. We need to design a flexible multisig system that balances security, usability, and recovery options.

## Decision
Implement a modular multisig architecture supporting various M-of-N configurations with different key storage mechanisms.

### Supported Configurations

| Configuration | Use Case | Security Level | Recovery Options |
|--------------|----------|---------------|------------------|
| 1-of-2 | Backup mode | Low | High |
| 2-of-2 | Dual approval | Very High | Low |
| 2-of-3 | Standard vault | High | High |
| 3-of-5 | Enterprise | Very High | Medium |

### Key Types and Storage

1. **Device Key** (Secure Enclave)
   - Generated on device
   - Non-exportable
   - Protected by biometrics

2. **Passkey** (iCloud Keychain)
   - WebAuthn/FIDO2 standard
   - Synced across devices
   - E2E encrypted

3. **Hardware Key** (External)
   - Ledger/Trezor/Coldcard
   - Air-gapped option
   - User-controlled

4. **Guardian Key** (Optional Server)
   - HSM-stored
   - Encrypted at rest
   - Requires user authentication

### Transaction Flow

```mermaid
graph TD
    A[Create Transaction] --> B[Build PSBT]
    B --> C{Collect Signatures}
    C --> D[Device Key Sign]
    D --> E{M threshold met?}
    E -->|No| F[Request Hardware Sign]
    F --> G[Import Signature]
    G --> E
    E -->|Yes| H[Finalize Transaction]
    H --> I[Broadcast]
```

## Implementation Details

### Script Types
- **P2WSH** (Pay to Witness Script Hash) for SegWit multisig
- **P2TR** (Taproot) for future privacy-enhanced multisig
- BIP67 deterministic key sorting for compatibility

### PSBT (Partially Signed Bitcoin Transaction)
- BIP174 standard for hardware wallet compatibility
- Support for:
  - QR code exchange (BCUR encoding)
  - NFC communication
  - File import/export
  - Bluetooth transmission

### Key Derivation
```
m/48'/0'/0'/2'/0/0  # BIP48 P2WSH multisig
├── Cosigner 1: Device Key
├── Cosigner 2: Hardware Wallet
└── Cosigner 3: Recovery Passkey
```

## Architecture Components

```swift
protocol MultisigWallet {
    var configuration: MultisigConfig { get }
    var cosigners: [Cosigner] { get }
    func createTransaction(_ request: TransactionRequest) -> PSBT
    func addSignature(_ psbt: PSBT, signature: Signature) -> PSBT
    func canBroadcast(_ psbt: PSBT) -> Bool
}

protocol Cosigner {
    var id: String { get }
    var publicKey: PublicKey { get }
    var keyType: KeyType { get }
    func sign(_ psbt: PSBT) async throws -> Signature
}

enum KeyType {
    case secureEnclave
    case passkey
    case hardware(HardwareWalletType)
    case guardian
}
```

## Consequences

### Positive
- No single point of failure
- Flexible security levels
- Hardware wallet compatibility
- Standard Bitcoin script types
- Recovery without seed phrases

### Negative
- Increased transaction complexity
- Multiple signature collection UX
- Higher transaction fees (larger scripts)
- Coordination overhead for multiple parties

## Security Considerations

1. **Key Generation**
   - Use cryptographically secure random number generation
   - Verify key derivation paths match across cosigners
   - Test address generation before funding

2. **Signature Verification**
   - Verify each signature independently
   - Check signature count meets threshold
   - Validate against malleability attacks

3. **Recovery Procedures**
   - Document and test all recovery paths
   - Implement key rotation capabilities
   - Time-locked recovery options for inheritance

## Alternatives Considered

1. **Single-Signature with Backup**
   - Rejected: Single point of failure

2. **Shamir's Secret Sharing**
   - Rejected: More complex, requires reconstruction

3. **Smart Contract Wallet**
   - Rejected: Not native to Bitcoin

## References
- [BIP48](https://github.com/bitcoin/bips/blob/master/bip-0048.mediawiki) - Derivation scheme for P2WSH multisig
- [BIP67](https://github.com/bitcoin/bips/blob/master/bip-0067.mediawiki) - Deterministic P2SH multisig addresses
- [BIP174](https://github.com/bitcoin/bips/blob/master/bip-0174.mediawiki) - Partially Signed Bitcoin Transactions