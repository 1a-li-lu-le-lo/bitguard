//
//  PasskeyManager.swift
//  BitGuard
//
//  Apple Passkey integration for secure authentication and recovery.
//

import Foundation
import AuthenticationServices
import CryptoKit
import Combine

// MARK: - Passkey Manager Protocol

public protocol PasskeyManagerProtocol {
    func createPasskey(for walletId: UUID, challenge: Data) async throws -> PasskeyCredential
    func authenticateWithPasskey(credentialId: String, challenge: Data) async throws -> PasskeyAuthenticationResult
    func getAvailablePasskeys() async throws -> [PasskeyInfo]
    func deletePasskey(credentialId: String) async throws
    func isPasskeyAvailable() -> Bool
    func createRecoveryPasskey(encryptedSeed: Data, metadata: RecoveryMetadata) async throws -> PasskeyCredential
    func recoverWithPasskey(credentialId: String, challenge: Data) async throws -> RecoveryData
}

// MARK: - Passkey Manager Implementation

@MainActor
public class PasskeyManager: NSObject, PasskeyManagerProtocol {

    private let relyingParty = "bitguard.app"
    private let domain = "bitguard.app"
    private var authenticationAnchor: ASPresentationAnchor?

    public override init() {
        super.init()
    }

    // MARK: - Availability Check

    public func isPasskeyAvailable() -> Bool {
        return ASAuthorizationPlatformPublicKeyCredentialProvider.isSupported
    }

    // MARK: - Passkey Creation

    public func createPasskey(for walletId: UUID, challenge: Data) async throws -> PasskeyCredential {
        guard isPasskeyAvailable() else {
            throw PasskeyError.notSupported
        }

        let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: relyingParty)

        // Create registration request
        let registrationRequest = provider.createCredentialRegistrationRequest(
            challenge: challenge,
            name: "BitGuard Wallet \(walletId.uuidString.prefix(8))",
            userID: walletId.asData
        )

        // Configure attestation and user verification
        registrationRequest.attestationPreference = .direct
        registrationRequest.userVerificationPreference = .required

        // Execute registration
        let authController = ASAuthorizationController(authorizationRequests: [registrationRequest])
        authController.delegate = self
        authController.presentationContextProvider = self

        return try await withCheckedThrowingContinuation { continuation in
            self.registrationContinuation = continuation
            authController.performRequests()
        }
    }

    // MARK: - Passkey Authentication

    public func authenticateWithPasskey(credentialId: String, challenge: Data) async throws -> PasskeyAuthenticationResult {
        guard isPasskeyAvailable() else {
            throw PasskeyError.notSupported
        }

        let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: relyingParty)

        // Create assertion request
        let assertionRequest = provider.createCredentialAssertionRequest(challenge: challenge)
        assertionRequest.allowedCredentials = [
            ASAuthorizationPlatformPublicKeyCredentialDescriptor(credentialID: Data(base64Encoded: credentialId)!)
        ]
        assertionRequest.userVerificationPreference = .required

        // Execute assertion
        let authController = ASAuthorizationController(authorizationRequests: [assertionRequest])
        authController.delegate = self
        authController.presentationContextProvider = self

        return try await withCheckedThrowingContinuation { continuation in
            self.authenticationContinuation = continuation
            authController.performRequests()
        }
    }

    // MARK: - Recovery Passkey

    public func createRecoveryPasskey(encryptedSeed: Data, metadata: RecoveryMetadata) async throws -> PasskeyCredential {
        let challenge = generateChallenge()

        // Embed recovery data in the user handle
        let recoveryPayload = RecoveryPayload(
            encryptedSeed: encryptedSeed,
            metadata: metadata
        )

        let recoveryData = try JSONEncoder().encode(recoveryPayload)
        let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: relyingParty)

        let registrationRequest = provider.createCredentialRegistrationRequest(
            challenge: challenge,
            name: "BitGuard Recovery - \(metadata.walletName)",
            userID: recoveryData
        )

        registrationRequest.attestationPreference = .direct
        registrationRequest.userVerificationPreference = .required

        let authController = ASAuthorizationController(authorizationRequests: [registrationRequest])
        authController.delegate = self
        authController.presentationContextProvider = self

        return try await withCheckedThrowingContinuation { continuation in
            self.registrationContinuation = continuation
            authController.performRequests()
        }
    }

    public func recoverWithPasskey(credentialId: String, challenge: Data) async throws -> RecoveryData {
        let authResult = try await authenticateWithPasskey(credentialId: credentialId, challenge: challenge)

        // Extract recovery data from user handle
        guard let userHandle = authResult.userHandle,
              let recoveryPayload = try? JSONDecoder().decode(RecoveryPayload.self, from: userHandle) else {
            throw PasskeyError.invalidRecoveryData
        }

        return RecoveryData(
            encryptedSeed: recoveryPayload.encryptedSeed,
            metadata: recoveryPayload.metadata,
            signature: authResult.signature
        )
    }

    // MARK: - Passkey Management

    public func getAvailablePasskeys() async throws -> [PasskeyInfo] {
        // Note: iOS doesn't provide a direct API to list passkeys
        // This would typically be managed through your own storage
        // or by attempting authentication with known credential IDs

        // For now, return empty array as iOS doesn't expose this functionality
        return []
    }

    public func deletePasskey(credentialId: String) async throws {
        // Note: iOS doesn't provide a direct API to delete passkeys programmatically
        // Users must delete them through Settings > Passwords & Keychain
        throw PasskeyError.deletionNotSupported
    }

    // MARK: - Utility Methods

    private func generateChallenge() -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else {
            return Data()
        }
        return Data(bytes)
    }

    // MARK: - Continuation Storage

    private var registrationContinuation: CheckedContinuation<PasskeyCredential, Error>?
    private var authenticationContinuation: CheckedContinuation<PasskeyAuthenticationResult, Error>?
}

// MARK: - ASAuthorizationControllerDelegate

extension PasskeyManager: ASAuthorizationControllerDelegate {

    public func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {

        if let credential = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialRegistration {
            // Handle registration
            let passkeyCredential = PasskeyCredential(
                credentialId: credential.credentialID.base64EncodedString(),
                publicKey: credential.rawClientDataJSON,
                attestation: credential.rawAttestationObject
            )

            registrationContinuation?.resume(returning: passkeyCredential)
            registrationContinuation = nil

        } else if let credential = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialAssertion {
            // Handle authentication
            let authResult = PasskeyAuthenticationResult(
                credentialId: credential.credentialID.base64EncodedString(),
                signature: credential.signature,
                userHandle: credential.userID,
                clientDataJSON: credential.rawClientDataJSON,
                authenticatorData: credential.rawAuthenticatorData
            )

            authenticationContinuation?.resume(returning: authResult)
            authenticationContinuation = nil
        }
    }

    public func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        let passkeyError: PasskeyError

        if let authError = error as? ASAuthorizationError {
            switch authError.code {
            case .canceled:
                passkeyError = .userCancelled
            case .failed:
                passkeyError = .authenticationFailed(authError.localizedDescription)
            case .invalidResponse:
                passkeyError = .invalidResponse
            case .notHandled:
                passkeyError = .notHandled
            case .unknown:
                passkeyError = .unknown(authError.localizedDescription)
            @unknown default:
                passkeyError = .unknown(authError.localizedDescription)
            }
        } else {
            passkeyError = .unknown(error.localizedDescription)
        }

        registrationContinuation?.resume(throwing: passkeyError)
        authenticationContinuation?.resume(throwing: passkeyError)
        registrationContinuation = nil
        authenticationContinuation = nil
    }
}

// MARK: - ASAuthorizationControllerPresentationContextProviding

extension PasskeyManager: ASAuthorizationControllerPresentationContextProviding {

    public func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        return authenticationAnchor ?? ASPresentationAnchor()
    }

    public func setAuthenticationAnchor(_ anchor: ASPresentationAnchor) {
        self.authenticationAnchor = anchor
    }
}

// MARK: - Data Models

public struct PasskeyCredential: Codable {
    public let credentialId: String
    public let publicKey: Data
    public let attestation: Data?
    public let createdAt: Date

    public init(credentialId: String, publicKey: Data, attestation: Data?) {
        self.credentialId = credentialId
        self.publicKey = publicKey
        self.attestation = attestation
        self.createdAt = Date()
    }
}

public struct PasskeyAuthenticationResult {
    public let credentialId: String
    public let signature: Data
    public let userHandle: Data?
    public let clientDataJSON: Data
    public let authenticatorData: Data
}

public struct PasskeyInfo: Codable, Identifiable {
    public let id: String
    public let credentialId: String
    public let name: String
    public let createdAt: Date
    public let lastUsed: Date?

    public init(credentialId: String, name: String, createdAt: Date, lastUsed: Date? = nil) {
        self.id = credentialId
        self.credentialId = credentialId
        self.name = name
        self.createdAt = createdAt
        self.lastUsed = lastUsed
    }
}

public struct RecoveryMetadata: Codable {
    public let walletId: UUID
    public let walletName: String
    public let createdAt: Date
    public let requiredSignatures: Int
    public let totalCosigners: Int
    public let derivationPath: String

    public init(
        walletId: UUID,
        walletName: String,
        requiredSignatures: Int,
        totalCosigners: Int,
        derivationPath: String
    ) {
        self.walletId = walletId
        self.walletName = walletName
        self.createdAt = Date()
        self.requiredSignatures = requiredSignatures
        self.totalCosigners = totalCosigners
        self.derivationPath = derivationPath
    }
}

private struct RecoveryPayload: Codable {
    let encryptedSeed: Data
    let metadata: RecoveryMetadata
}

public struct RecoveryData {
    public let encryptedSeed: Data
    public let metadata: RecoveryMetadata
    public let signature: Data
}

// MARK: - Passkey Errors

public enum PasskeyError: LocalizedError {
    case notSupported
    case userCancelled
    case authenticationFailed(String)
    case invalidResponse
    case notHandled
    case unknown(String)
    case invalidRecoveryData
    case deletionNotSupported

    public var errorDescription: String? {
        switch self {
        case .notSupported:
            return "Passkeys are not supported on this device"
        case .userCancelled:
            return "User cancelled the authentication request"
        case .authenticationFailed(let message):
            return "Authentication failed: \(message)"
        case .invalidResponse:
            return "Invalid response from authentication"
        case .notHandled:
            return "Authentication request was not handled"
        case .unknown(let message):
            return "Unknown error: \(message)"
        case .invalidRecoveryData:
            return "Invalid recovery data in passkey"
        case .deletionNotSupported:
            return "Passkey deletion must be done through iOS Settings"
        }
    }
}

// MARK: - Extensions

extension UUID {
    var asData: Data {
        var uuid = self.uuid
        return withUnsafeBytes(of: &uuid) { Data($0) }
    }
}

// MARK: - Passkey Integration Service

public class PasskeyIntegrationService {
    private let passkeyManager: PasskeyManagerProtocol
    private let secureEnclaveManager: SecureEnclaveManagerProtocol

    public init(
        passkeyManager: PasskeyManagerProtocol,
        secureEnclaveManager: SecureEnclaveManagerProtocol
    ) {
        self.passkeyManager = passkeyManager
        self.secureEnclaveManager = secureEnclaveManager
    }

    // MARK: - Wallet Recovery Integration

    public func createWalletWithPasskeyBackup(
        name: String,
        config: WalletCreationConfig
    ) async throws -> (Wallet, PasskeyCredential) {

        // Generate wallet keys using Secure Enclave
        let masterKey = try secureEnclaveManager.generateKey(
            tag: "wallet_master_\(UUID().uuidString)"
        )

        // Create derived keys for multisig
        // ... (wallet creation logic would go here)

        // Create a dummy wallet for this example
        let wallet = Wallet(
            id: UUID(),
            name: name,
            type: config.walletType,
            status: .active,
            network: config.network,
            multisigConfig: MultisigConfiguration(
                requiredSignatures: config.requiredSignatures,
                totalCosigners: config.totalCosigners,
                cosigners: [],
                scriptType: config.scriptType
            ),
            balance: .zero,
            createdAt: Date(),
            lastSyncAt: nil,
            canSign: true,
            availableSigners: config.requiredSignatures
        )

        // Create encrypted recovery data
        let recoveryMetadata = RecoveryMetadata(
            walletId: wallet.id,
            walletName: wallet.name,
            requiredSignatures: config.requiredSignatures,
            totalCosigners: config.totalCosigners,
            derivationPath: "m/48'/0'/0'/2'"  // Standard multisig path
        )

        // Encrypt the master key for recovery
        let encryptedSeed = try secureEnclaveManager.encrypt(
            data: masterKey.rawRepresentation,
            using: masterKey
        )

        // Create recovery passkey
        let passkeyCredential = try await passkeyManager.createRecoveryPasskey(
            encryptedSeed: encryptedSeed,
            metadata: recoveryMetadata
        )

        return (wallet, passkeyCredential)
    }

    public func recoverWalletFromPasskey(
        credentialId: String
    ) async throws -> Wallet {

        let challenge = Data(repeating: 0x42, count: 32)  // Generate proper challenge

        // Authenticate and recover data
        let recoveryData = try await passkeyManager.recoverWithPasskey(
            credentialId: credentialId,
            challenge: challenge
        )

        // Decrypt the seed using Secure Enclave
        // In production, you'd need to properly handle the encryption key
        // For now, we'll create a dummy wallet based on the metadata

        let wallet = Wallet(
            id: recoveryData.metadata.walletId,
            name: recoveryData.metadata.walletName,
            type: .standard,  // Default type, could be stored in metadata
            status: .syncing,  // Start as syncing for recovery
            network: .mainnet,
            multisigConfig: MultisigConfiguration(
                requiredSignatures: recoveryData.metadata.requiredSignatures,
                totalCosigners: recoveryData.metadata.totalCosigners,
                cosigners: [],
                scriptType: .p2wsh
            ),
            balance: .zero,
            createdAt: recoveryData.metadata.createdAt,
            lastSyncAt: nil,
            canSign: false,  // Will need to setup signing after recovery
            availableSigners: 0
        )

        return wallet
    }

    // MARK: - Authentication Integration

    public func authenticateForTransaction(
        credentialId: String,
        transactionData: Data
    ) async throws -> Data {

        // Use transaction data as challenge
        let challenge = transactionData.prefix(32)

        let authResult = try await passkeyManager.authenticateWithPasskey(
            credentialId: credentialId,
            challenge: Data(challenge)
        )

        // Return the signature for use in transaction
        return authResult.signature
    }
}