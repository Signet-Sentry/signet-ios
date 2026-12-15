import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(UIKit)
import UIKit
#endif

/// iOS client for Signet. Posts a mobile device profile to `/v1/collect` and returns a session id
/// that your server sends to `/v1/assess`. Does not read the advertising identifier (IDFA).
public struct SignetClient: Sendable {
    public var siteKey: String
    public var baseURL: URL
    public var appId: String
    /// Short timeout so checkout never waits on Signet. Default 3 seconds.
    public var timeout: TimeInterval
    /// Keep a durable device id (a random UUID) in the Keychain and send it as the primary identifier. Default on. Set false to send only `identifierForVendor`.
    public var useDurableId: Bool
    /// Full Keychain access group (`$(AppIdentifierPrefix)com.your.group`) to share one id across your apps. Each app needs it in its
    /// `keychain-access-groups` entitlement; if the group is unusable the SDK keeps an app-private id instead.
    public var keychainAccessGroup: String?
    /// Prove to Signet that requests come from your genuine app on a real Apple device (App Attest, iOS 14+). Off by default; turn it on
    /// together with attestation for your account (the dashboard, Products → Devices → Mobile app attestation). Adds one round trip (the challenge) to `collect()`.
    public var useAppAttest: Bool
    /// Send the last position the device already has when your app holds location permission, so the answer can say which area the
    /// device is in (as an ID that holds no position). Default on. The SDK never asks for the permission and never starts location
    /// updates: without permission nothing is read. Set false to send no position at all.
    public var allowLocation: Bool

    public init(siteKey: String, baseURL: URL = URL(string: "https://signetsentry.com")!, appId: String, timeout: TimeInterval = 3,
                useDurableId: Bool = true, keychainAccessGroup: String? = nil, useAppAttest: Bool = false, allowLocation: Bool = true)
    {
        self.useAppAttest = useAppAttest
        self.allowLocation = allowLocation
        self.siteKey = siteKey
        self.baseURL = baseURL
        self.appId = appId
        self.timeout = timeout
        self.useDurableId = useDurableId
        self.keychainAccessGroup = keychainAccessGroup
    }

    /// The stores tried in order: the shared access group (when configured), then the app's own Keychain.
    func durableStores() -> [DurableIdStore] {
        #if canImport(Security)
        var stores: [DurableIdStore] = []
        if let group = keychainAccessGroup, !group.isEmpty { stores.append(KeychainDurableIdStore(accessGroup: group)) }
        stores.append(KeychainDurableIdStore())
        return stores
        #else
        return []
        #endif
    }

    /// Delete the durable id (for example when the person asks to be forgotten). A new one is created on the next `collect()`.
    public func resetDurableId() {
        for store in durableStores() { store.delete() }
    }

    /// Collect a device profile and return a `session_id`. Throws on a timeout or HTTP error;
    /// callers should continue the payment flow and log the failure.
    ///
    /// From a successful collect until the next one starts (or `stopWatching()`), the SDK watches the session: a VPN going up or down,
    /// the screen being captured, a call starting or ending, a debugger attaching. When one changes it posts an update for the session,
    /// at most one a second and ten a session. It asks for no permission and no entitlement.
    public func collect() async throws -> String {
        await W.shared.stop()
        let durable = useDurableId ? DurableId.resolve(stores: durableStores()) : nil
        let ui = await MainActor.run { G.ui() }
        let facts = Signals.facts(durable: durable, vendorId: Signals.vendorId(), ui: ui, location: allowLocation)
        var body = try Signals.collectPayload(appId: appId, facts: facts)
        var sentAttestation = false
        if useAppAttest, let challenge = await fetchChallenge(), let attestation = await AppAttest.payload(challenge: challenge),
           var json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        {
            json["challenge"] = challenge
            json["attestation"] = attestation
            sentAttestation = attestation["attestation"] != nil
            body = try JSONSerialization.data(withJSONObject: json)
        }
        var req = URLRequest(url: baseURL.appendingPathComponent("v1/collect"))
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue(siteKey, forHTTPHeaderField: "X-Signet-Site-Key")
        req.setValue(appId, forHTTPHeaderField: "X-Signet-App-Id")
        req.setValue(Signals.userAgent(), forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw SignetError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw SignetError.http(http.statusCode, String(data: data, encoding: .utf8))
        }
        let parsed = try JSONDecoder().decode(CollectResponse.self, from: data)
        guard let sid = parsed.sessionId, !sid.isEmpty else { throw SignetError.invalidResponse }
        if useAppAttest { AppAttest.recordResult(sentAttestation: sentAttestation, status: parsed.attestation) }
        if let token = parsed.updateToken { await W.shared.start(V(request: req, appId: appId, id: sid, token: token, last: facts.u?.state)) }
        return sid
    }

    /// Runs `callback` on the main queue each time Signet took an update for the session being watched (see `collect()`). It is given
    /// nothing: not the verdict, not what changed. Use it to ask your server to assess the session again; your server reads the answer.
    public static func onChange(_ callback: @escaping @Sendable () -> Void) {
        Task { await W.shared.listen(callback) }
    }

    /// Stops watching the session the last `collect()` started. The next `collect()` watches its own.
    public static func stopWatching() async {
        await W.shared.stop()
    }

    /// A single-use challenge for this collect (nil on any failure: collection then goes ahead without attestation).
    func fetchChallenge() async -> String? {
        guard var components = URLComponents(url: baseURL.appendingPathComponent("v1/challenge"), resolvingAgainstBaseURL: false) else { return nil }
        components.queryItems = [URLQueryItem(name: "k", value: siteKey)]
        guard let url = components.url else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = timeout
        req.setValue(appId, forHTTPHeaderField: "X-Signet-App-Id")
        guard let result = try? await URLSession.shared.data(for: req),
              let http = result.1 as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: result.0) as? [String: Any] else { return nil }
        return json["challenge"] as? String
    }
}

public enum SignetError: Error, Sendable {
    case invalidResponse
    case http(Int, String?)
}

private struct CollectResponse: Decodable {
    let sessionId: String?
    let updateToken: String?
    let attestation: String?
    enum CodingKeys: String, CodingKey { case sessionId = "session_id"; case updateToken = "update_token"; case attestation }
}
