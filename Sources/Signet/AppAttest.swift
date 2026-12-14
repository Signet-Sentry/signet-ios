import Foundation
#if canImport(DeviceCheck) && canImport(CryptoKit)
import DeviceCheck
import CryptoKit
#endif

/// Apple App Attest. Opt in with `SignetClient(useAppAttest: true)` and turn attestation on for your account, with your Apple
/// team ID, in the dashboard, Products → Devices → Mobile app attestation.
enum AppAttest {
    static let keyIdKey = "com.signetsentry.appattest.keyid"
    static let registeredKey = "com.signetsentry.appattest.registered"

    static func clientDataHash(challenge: String) -> Data {
        #if canImport(CryptoKit)
        return Data(SHA256.hash(data: Data(("signet-attest:" + challenge).utf8)))
        #else
        return Data()
        #endif
    }

    /// The `attestation` object for the collect payload, or nil when App Attest is unavailable (simulator, old iOS, unsupported device).
    static func payload(challenge: String) async -> [String: Any]? {
        #if canImport(DeviceCheck) && canImport(CryptoKit)
        guard #available(iOS 14.0, macOS 11.0, tvOS 15.0, *) else { return nil }
        let service = DCAppAttestService.shared
        guard service.isSupported else { return nil }
        let hash = clientDataHash(challenge: challenge)
        let defaults = UserDefaults.standard
        do {
            if let keyId = defaults.string(forKey: keyIdKey), defaults.bool(forKey: registeredKey) {
                let assertion = try await service.generateAssertion(keyId, clientDataHash: hash)
                return ["type": "ios", "key_id": keyId, "assertion": assertion.base64EncodedString()]
            }
            let keyId = try await service.generateKey()
            let attestation = try await service.attestKey(keyId, clientDataHash: hash)
            defaults.set(keyId, forKey: keyIdKey)
            defaults.set(false, forKey: registeredKey)
            return ["type": "ios", "key_id": keyId, "attestation": attestation.base64EncodedString()]
        } catch {
            reset()
            return nil
        }
        #else
        return nil
        #endif
    }

    /// Called with the `attestation` field of the collect response.
    static func recordResult(sentAttestation: Bool, status: String?) {
        guard let status = status else { return }
        if status == "verified" {
            if sentAttestation { UserDefaults.standard.set(true, forKey: registeredKey) }
        } else if status == "failed" {
            reset()
        }
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: keyIdKey)
        UserDefaults.standard.removeObject(forKey: registeredKey)
    }
}
