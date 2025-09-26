# Threat Model

## 🎯 Overview

This document provides a comprehensive threat model for BitGuard, analyzing potential attack vectors, adversary capabilities, and security mitigations. Our threat model follows the STRIDE methodology and covers all system components.

## 🏛️ System Architecture Context

### Assets Under Protection

#### Primary Assets
1. **Bitcoin Private Keys**: Core cryptographic material for Bitcoin control
2. **Wallet Seeds**: Master entropy for HD wallet generation
3. **Transaction Data**: Spending patterns and financial information
4. **User Authentication Data**: Biometric templates and access credentials

#### Secondary Assets
1. **Wallet Configuration**: Multisig setup and derivation paths
2. **Address Information**: Generated addresses and their metadata
3. **Application Data**: User preferences and wallet history
4. **Hardware Wallet Connections**: Trusted device relationships

## 👤 Adversary Model

### Adversary Types

#### 1. Remote Network Attacker
- **Capabilities**:
  - Network traffic interception and modification
  - Man-in-the-middle attacks
  - DNS manipulation
  - BGP hijacking
- **Limitations**:
  - No physical access to device
  - Cannot break TLS encryption
  - Cannot compromise iOS system integrity
- **Goals**:
  - Intercept transactions
  - Redirect payments
  - Steal wallet information

#### 2. Local Device Attacker
- **Capabilities**:
  - Physical access to unlocked device
  - Memory dump attempts
  - Side-channel analysis
  - Debugging and reverse engineering
- **Limitations**:
  - Cannot break Secure Enclave
  - Cannot extract biometric data
  - Limited time with device
- **Goals**:
  - Extract private keys
  - Install malware
  - Clone wallet data

#### 3. Malicious Application
- **Capabilities**:
  - Share device resources
  - Access shared iOS services
  - Inter-process communication
  - Clipboard monitoring
- **Limitations**:
  - iOS sandbox restrictions
  - No direct access to other app data
  - Cannot access Secure Enclave
- **Goals**:
  - Steal clipboard data
  - Perform social engineering
  - Resource exhaustion attacks

#### 4. Compromised Hardware Wallet
- **Capabilities**:
  - Malicious firmware updates
  - False transaction display
  - Weak random number generation
  - Backdoor implementations
- **Limitations**:
  - Cannot access iOS Secure Enclave
  - Limited to hardware wallet functions
  - PSBT validation on iOS side
- **Goals**:
  - Generate weak keys
  - Sign unauthorized transactions
  - Leak private key material

#### 5. Social Engineering Attacker
- **Capabilities**:
  - Psychological manipulation
  - Phishing attacks
  - Impersonation
  - Information gathering
- **Limitations**:
  - Cannot bypass technical controls
  - Requires user cooperation
  - Detection through user education
- **Goals**:
  - Trick users into revealing secrets
  - Authorize malicious transactions
  - Install malicious software

### Adversary Assumptions

#### What Adversaries CAN Do
- Monitor all network traffic
- Compromise external services
- Gain temporary physical access to devices
- Perform sophisticated social engineering
- Use advanced cryptanalytic techniques
- Deploy zero-day exploits against iOS
- Compromise hardware wallet manufacturers

#### What Adversaries CANNOT Do
- Break properly implemented cryptography (secp256k1, AES, etc.)
- Extract data from iOS Secure Enclave
- Modify iOS system integrity without jailbreak
- Break hardware security of uncompromised devices
- Violate fundamental mathematical assumptions

## 🚨 Threat Analysis (STRIDE)

### Spoofing Identity

#### Threat: Fake Hardware Wallet
- **Description**: Attacker provides malicious hardware wallet that appears legitimate
- **Impact**: Private keys generated with weak entropy or known to attacker
- **Likelihood**: Medium
- **Mitigation**: Hardware attestation and entropy validation

#### Threat: Fake Network Service
- **Description**: Attacker impersonates Bitcoin network services
- **Impact**: Transaction redirection, false balance information
- **Likelihood**: High
- **Mitigation**: Certificate pinning, multiple node validation

### Tampering

#### Threat: Transaction Modification
- **Description**: Attacker modifies transaction data during signing
- **Impact**: Funds sent to wrong address or amount
- **Likelihood**: Medium
- **Mitigation**: Transaction hash verification before and after signing

#### Threat: Memory Corruption
- **Description**: Attacker modifies sensitive data in memory
- **Impact**: Private key exposure, transaction modification
- **Likelihood**: Low
- **Mitigation**: Memory protection, secure clearing, ASLR

### Repudiation

#### Threat: Transaction Denial
- **Description**: User claims they didn't authorize a transaction
- **Impact**: Disputes over legitimate transactions
- **Likelihood**: Low
- **Mitigation**: Comprehensive audit logging with biometric verification

### Information Disclosure

#### Threat: Private Key Extraction
- **Description**: Attacker gains access to private keys
- **Impact**: Complete compromise of wallet funds
- **Likelihood**: Low
- **Mitigation**: Hardware-backed storage, multi-layer encryption

#### Threat: Address Correlation
- **Description**: Attacker correlates addresses to user identity
- **Impact**: Loss of financial privacy
- **Likelihood**: High
- **Mitigation**: Address reuse prevention, gap limit implementation

#### Threat: Memory Dump Analysis
- **Description**: Attacker analyzes memory dumps for sensitive data
- **Impact**: Exposure of keys, seeds, or transaction data
- **Likelihood**: Medium
- **Mitigation**: Secure memory clearing with multiple overwrite patterns

### Denial of Service

#### Threat: Resource Exhaustion
- **Description**: Attacker consumes device resources
- **Impact**: Application becomes unresponsive
- **Likelihood**: Medium
- **Mitigation**: Rate limiting, input validation, graceful degradation

#### Threat: Network Disruption
- **Description**: Attacker disrupts network connectivity
- **Impact**: Cannot broadcast transactions or sync wallet
- **Likelihood**: High
- **Mitigation**: Multiple endpoints, offline operation, graceful handling

### Elevation of Privilege

#### Threat: iOS Jailbreak Exploitation
- **Description**: Attacker exploits jailbroken device vulnerabilities
- **Impact**: Bypass iOS security controls
- **Likelihood**: Low
- **Mitigation**: Jailbreak detection and functionality restriction

## 🛡️ Security Controls

### Preventive Controls

#### Cryptographic Controls
- **Key Generation**: Hardware-backed entropy from Secure Enclave
- **Encryption**: Multi-layer encryption (ECIES + ChaCha20-Poly1305)
- **Signatures**: secp256k1 ECDSA with proper nonce generation
- **Hash Functions**: SHA-256, RIPEMD-160 for address generation

#### Access Controls
- **Authentication**: Biometric (Face ID/Touch ID) + optional passcode
- **Authorization**: Role-based access to wallet functions
- **Session Management**: Automatic timeout and re-authentication
- **Rate Limiting**: Prevent brute force attacks

### Detective Controls

#### Security Monitoring
- Real-time anomaly detection
- Failed authentication tracking
- Device change monitoring
- Network anomaly detection

#### Audit Logging
- Comprehensive security event logging
- Tamper-evident log storage
- Regular log analysis
- Incident correlation

### Corrective Controls

#### Incident Response
- Automated security incident handling
- Account lockdown procedures
- Emergency response protocols
- User notification systems

## 🔬 Advanced Threat Analysis

### Side-Channel Attacks

#### Timing Attacks
- **Threat**: Extract secrets through timing analysis
- **Mitigation**: Constant-time cryptographic operations
- **Status**: ✅ Mitigated

#### Power Analysis
- **Threat**: Extract keys through power consumption analysis
- **Mitigation**: Secure Enclave hardware protection
- **Status**: ✅ Mitigated

#### Electromagnetic Emanation
- **Threat**: Extract data through electromagnetic emissions
- **Mitigation**: Hardware-based protection, signal masking
- **Status**: ✅ Mitigated

### Fault Injection Attacks

#### Clock/Voltage Glitching
- **Threat**: Modify execution through hardware manipulation
- **Mitigation**: Hardware protection, error detection
- **Status**: ✅ Mitigated

#### Laser Fault Injection
- **Threat**: Modify memory or computation with focused laser
- **Mitigation**: Physical security recommendations
- **Status**: ⚠️ User-dependent

### Supply Chain Attacks

#### Compromised Hardware
- **Threat**: Malicious hardware components
- **Mitigation**: Hardware attestation, vendor verification
- **Status**: ✅ Mitigated

#### Malicious Dependencies
- **Threat**: Compromised third-party libraries
- **Mitigation**: Dependency verification, secure build
- **Status**: ✅ Mitigated

## 📊 Risk Assessment Matrix

| Threat Category | Likelihood | Impact | Risk Level | Mitigation Status |
|----------------|------------|--------|------------|------------------|
| Private Key Extraction | Low | Critical | High | ✅ Mitigated |
| Transaction Tampering | Medium | High | High | ✅ Mitigated |
| Network MITM | High | Medium | High | ✅ Mitigated |
| Social Engineering | High | High | High | ⚠️ Partially Mitigated |
| Device Compromise | Low | High | Medium | ✅ Mitigated |
| Hardware Wallet Attack | Medium | High | High | ✅ Mitigated |
| Side-Channel Attack | Low | High | Medium | ✅ Mitigated |
| Memory Attack | Medium | Medium | Medium | ✅ Mitigated |
| DoS Attack | High | Low | Medium | ✅ Mitigated |
| Supply Chain Attack | Low | High | Medium | ⚠️ Partially Mitigated |

## 🎯 Security Objectives

### Primary Objectives
1. **Confidentiality**: Private keys remain secret under all circumstances
2. **Integrity**: Transactions cannot be modified without detection
3. **Availability**: Wallet functions remain accessible to authorized users
4. **Authentication**: Only authorized users can access wallet functions
5. **Non-repudiation**: Transaction signatures provide proof of authorization

### Security Requirements
- **Zero Private Key Exposure**: Private keys never exist in plaintext outside Secure Enclave
- **Perfect Forward Secrecy**: Compromise of current keys doesn't compromise past transactions
- **Multi-Factor Authentication**: Require multiple authentication factors
- **Audit Trail**: Complete log of all security-relevant events
- **Tamper Detection**: Detect and respond to tampering attempts

## 🔄 Threat Model Maintenance

### Regular Updates
- **Quarterly Reviews**: Assess new threats and vulnerabilities
- **Annual Comprehensive Review**: Full threat model revision
- **Incident-Driven Updates**: Update after security incidents
- **Technology Changes**: Update when adopting new technologies

### Threat Intelligence
- **Industry Monitoring**: Track Bitcoin and cryptocurrency threats
- **Vulnerability Databases**: Monitor CVE databases and security advisories
- **Research Community**: Follow security research and publications
- **Peer Collaboration**: Share threat intelligence with industry peers

### Continuous Improvement
- **Red Team Exercises**: Regular penetration testing
- **Bug Bounty Programs**: Crowdsourced vulnerability discovery
- **Security Audits**: Independent security assessments
- **User Feedback**: Incorporate security concerns from users