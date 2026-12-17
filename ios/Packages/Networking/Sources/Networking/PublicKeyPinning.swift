import CryptoKit
import Foundation
import Security

/// The SHA-256 fingerprint of a server's public key (SPKI), in Base64.
///
/// `openssl x509 -in cert.pem -pubkey -noout | openssl pkey -pubin -outform der |
/// openssl dgst -sha256 -binary | base64` prints the same value (see `backend/scripts/print-pin.sh`).
public struct PublicKeyPin: Hashable, Sendable {
    public let value: String

    public init(_ value: String) { self.value = value }

    /// Fingerprint of the certificate's public key, or `nil` when the key type is not supported.
    public init?(certificate: SecCertificate) {
        guard
            let key = SecCertificateCopyKey(certificate),
            let raw = SecKeyCopyExternalRepresentation(key, nil) as Data?,
            let attributes = SecKeyCopyAttributes(key) as? [CFString: Any],
            let header = Self.asn1Header(
                type: attributes[kSecAttrKeyType] as? String,
                bits: attributes[kSecAttrKeySizeInBits] as? Int
            )
        else { return nil }
        // The system gives the bare key; the SPKI the pin is defined on is "header + bare key".
        self.value = Data(SHA256.hash(data: header + raw)).base64EncodedString()
    }

    /// The fixed ASN.1 prefix that turns a bare public key into a full SubjectPublicKeyInfo.
    private static func asn1Header(type: String?, bits: Int?) -> Data? {
        let header: [UInt8]?
        let rsa = kSecAttrKeyTypeRSA as String
        let elliptic = kSecAttrKeyTypeECSECPrimeRandom as String
        switch (type, bits) {
        case (rsa, 2048?):
            header = [
                0x30, 0x82, 0x01, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86,
                0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0f, 0x00,
            ]
        case (rsa, 4096?):
            header = [
                0x30, 0x82, 0x02, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86,
                0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0f, 0x00,
            ]
        case (elliptic, 256?):
            header = [
                0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02,
                0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
                0x42, 0x00,
            ]
        default:
            header = nil
        }
        return header.map { Data($0) }
    }
}

/// Decides whether a server may be trusted, by comparing its public key with a fixed list.
///
/// ADR-005: two pins, the current key and a backup key kept offline, so rotating the key
/// does not lock users out of the app.
public struct PinEvaluator: Sendable {
    public let pins: Set<PublicKeyPin>
    /// When `true` the certificate must also pass the system's normal checks (expiry, host name,
    /// trusted issuer). Only tests and the self-signed local mock turn this off.
    public let requiresSystemTrust: Bool

    public init(pins: Set<PublicKeyPin>, requiresSystemTrust: Bool = true) {
        self.pins = pins
        self.requiresSystemTrust = requiresSystemTrust
    }

    public func isTrusted(_ trust: SecTrust) -> Bool {
        if requiresSystemTrust, !SecTrustEvaluateWithError(trust, nil) { return false }
        guard
            let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
            let leaf = chain.first,
            let pin = PublicKeyPin(certificate: leaf)
        else { return false }
        return pins.contains(pin)
    }
}

/// Plugs a `PinEvaluator` into a `URLSession`: a connection whose key is not pinned is cancelled.
public final class PinningSessionDelegate: NSObject, URLSessionDelegate, Sendable {
    private let evaluator: PinEvaluator

    public init(evaluator: PinEvaluator) { self.evaluator = evaluator }

    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        guard
            challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
            let trust = challenge.protectionSpace.serverTrust,
            evaluator.isTrusted(trust)
        else { return (.cancelAuthenticationChallenge, nil) }
        return (.useCredential, URLCredential(trust: trust))
    }
}

public extension URLSession {
    /// A session that only talks to servers whose public key is in `evaluator`'s pins.
    static func pinned(_ evaluator: PinEvaluator) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        // Fail in 15 s instead of the default 60, so an unreachable server shows "Try again" soon.
        configuration.timeoutIntervalForRequest = 15
        return URLSession(
            configuration: configuration,
            delegate: PinningSessionDelegate(evaluator: evaluator),
            delegateQueue: nil
        )
    }
}
