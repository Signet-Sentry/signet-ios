import Foundation
#if canImport(Security)
import Security
#endif

/// Where the SDK keeps its durable device id. The default store is the iOS Keychain (`KeychainDurableIdStore`).
public protocol DurableIdStore: Sendable {
    func read() -> String?
    @discardableResult func write(_ id: String) -> Bool
    @discardableResult func delete() -> Bool
}

/// The outcome of looking up (or creating) the durable id.
struct DurableIdResult: Equatable {
    /// nil when no store could hold an id; the SDK then falls back to `identifierForVendor` alone.
    let id: String?
    /// "keychain" when an id was read from or written to a store, "unavailable" otherwise.
    let source: String
}

enum DurableId {
    static let keychainSource = "keychain"
    static let unavailableSource = "unavailable"

    static func isValid(_ value: String) -> Bool { UUID(uuidString: value) != nil }

    static func generate() -> String { UUID().uuidString.lowercased() }

    static func resolve(stores: [DurableIdStore], generate: () -> String = DurableId.generate) -> DurableIdResult {
        for (i, store) in stores.enumerated() {
            if let found = store.read(), isValid(found) {
                for earlier in stores[..<i] { _ = earlier.write(found) }
                return DurableIdResult(id: found, source: keychainSource)
            }
        }
        let fresh = generate()
        for store in stores where store.write(fresh) {
            let stored = store.read().flatMap { isValid($0) ? $0 : nil } ?? fresh
            return DurableIdResult(id: stored, source: keychainSource)
        }
        return DurableIdResult(id: nil, source: unavailableSource)
    }
}

#if canImport(Security)
/// A UUID kept as a generic-password Keychain item, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, never synchronised to iCloud.
/// Pass an `accessGroup` (your full group string, `$(AppIdentifierPrefix)com.your.group`) to share one id across your apps; every app
/// that uses it needs that group in its `keychain-access-groups` entitlement.
public struct KeychainDurableIdStore: DurableIdStore {
    public let service: String
    public let account: String
    public let accessGroup: String?

    public init(service: String = "com.signetsentry.device", account: String = "durable-id", accessGroup: String? = nil) {
        self.service = service
        self.account = account
        self.accessGroup = accessGroup
    }

    private func baseQuery() -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]
        if let group = accessGroup, !group.isEmpty { q[kSecAttrAccessGroup as String] = group }
        return q
    }

    public func read() -> String? {
        var q = baseQuery()
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public func write(_ id: String) -> Bool {
        let data = Data(id.utf8)
        var add = baseQuery()
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecSuccess { return true }
        if status == errSecDuplicateItem {
            return SecItemUpdate(baseQuery() as CFDictionary, [kSecValueData as String: data] as CFDictionary) == errSecSuccess
        }
        return false
    }

    @discardableResult
    public func delete() -> Bool {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
#endif
