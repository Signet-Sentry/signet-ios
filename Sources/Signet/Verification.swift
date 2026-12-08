import Foundation
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What can go wrong while the person is on Signet's verification page.
public enum SignetVerificationError: Error, Equatable, Sendable {
    /// The address is not a Signet verification link, or the callback scheme is not one an app can use.
    case invalidURL
    /// The person closed the page before it sent them back.
    case cancelled
    /// The page sent the person back without a verification id (the return address was not the app's).
    case noVerificationId
    /// Another verification is already on screen.
    case alreadyPresenting
    /// The system could not show the page.
    case failed(String)
}

/// Create the verification on your server with `return_url` set to an address with your app's scheme (for example
/// `com.example.shop://verified`), and list that scheme in your Verify settings (`app_schemes`). Signet only sends people back to schemes
/// the account listed. When the page is done it opens `com.example.shop://verified?verification_id=ver_...`, which ends the session here.
public enum SignetVerification {
    /// The verification id in the address the page sent the person back to, when that address has `scheme`. Nil otherwise.
    public static func verificationId(from callback: URL, scheme: String) -> String? {
        guard let s = callback.scheme, s.caseInsensitiveCompare(scheme) == .orderedSame,
              let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems,
              let id = items.first(where: { $0.name == "verification_id" })?.value, isVerificationId(id)
        else { return nil }
        return id
    }

    static func isVerificationId(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 80 && id.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "_" || $0 == "-" }
    }

    /// True when `scheme` can be used as a callback: an RFC 3986 scheme, not a web or system one.
    public static func isAppScheme(_ scheme: String) -> Bool {
        let never: Set<String> = ["http", "https", "javascript", "vbscript", "data", "file", "blob", "about", "ftp", "ws", "wss", "mailto", "tel",
                                  "sms", "intent", "content", "itms-apps", "itms-services", "maps", "prefs", "app-settings", "signet",
                                  "x-safari-https", "x-safari-http", "microsoft-edge", "microsoft-edge-https", "firefox-focus", "firefox-klar", "opera-http", "opera-https", "brave", "duckduckgo", "ddgquicklink", "samsunginternet", "vivaldi", "googlechrome", "googlechromes", "firefox", "opera", "edge"]
        guard scheme.count >= 3, scheme.count <= 64, let first = scheme.unicodeScalars.first, CharacterSet.lowercaseLetters.contains(first),
              scheme.unicodeScalars.allSatisfy({ ("a"..."z").contains(Character($0)) || ("0"..."9").contains(Character($0)) || "+-.".unicodeScalars.contains($0) })
        else { return false }
        return !never.contains(scheme) && !scheme.hasPrefix("x-apple-")
    }

    /// True when `url` looks like a hosted verification link (https, a `/v/` path). Plain http is allowed for a server on this machine.
    static func isVerificationLink(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased() else { return false }
        let local = host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "10.0.2.2"
        return (scheme == "https" || (scheme == "http" && local)) && url.path.hasPrefix("/v/")
    }

    /// The app's bundle id in lower case: the scheme `presentVerification` listens for when none is given.
    public static var defaultScheme: String? { Bundle.main.bundleIdentifier?.lowercased() }
}

#if canImport(AuthenticationServices) && (os(iOS) || os(macOS) || os(visionOS))
extension SignetVerification {
    /// Shows the hosted verification page in an `ASWebAuthenticationSession` and returns the verification id once the page sends the
    /// person back to `callbackScheme`. Read the outcome from your server (GET /v1/verifications/{id} or the webhook), never from here.
    ///
    /// - Parameters:
    ///   - url: the `url` your server got from `POST /v1/verifications`.
    ///   - callbackScheme: the scheme of the `return_url`; your bundle id in lower case when left out.
    ///   - ephemeral: use a private browser session (no shared cookies, and iOS asks no "wants to sign in" question). Default true.
    @MainActor
    public static func present(_ url: URL, callbackScheme: String? = nil, ephemeral: Bool = true) async throws -> String {
        guard let scheme = (callbackScheme ?? defaultScheme)?.lowercased(), isAppScheme(scheme), isVerificationLink(url) else {
            throw SignetVerificationError.invalidURL
        }
        if Presenter.current != nil { throw SignetVerificationError.alreadyPresenting }
        let presenter = Presenter()
        Presenter.current = presenter
        defer { Presenter.current = nil }
        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { callback, error in
                if let callback { continuation.resume(returning: callback); return }
                if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    continuation.resume(throwing: SignetVerificationError.cancelled); return
                }
                continuation.resume(throwing: SignetVerificationError.failed(error?.localizedDescription ?? "The page could not be shown."))
            }
            session.presentationContextProvider = presenter
            session.prefersEphemeralWebBrowserSession = ephemeral
            presenter.session = session
            if !session.start() { continuation.resume(throwing: SignetVerificationError.failed("The page could not be shown.")) }
        }
        guard let id = verificationId(from: callback, scheme: scheme) else { throw SignetVerificationError.noVerificationId }
        return id
    }

    /// Keeps the session alive while it is on screen and tells it which window to show over.
    @MainActor
    final class Presenter: NSObject, ASWebAuthenticationPresentationContextProviding {
        static var current: Presenter?
        var session: ASWebAuthenticationSession?

        nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
            MainActor.assumeIsolated {
                #if canImport(UIKit)
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first ?? ASPresentationAnchor()
                #else
                return NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first ?? ASPresentationAnchor()
                #endif
            }
        }
    }
}

/// `presentVerification(url)`, the name the guide and the other SDKs use.
@MainActor
public func presentVerification(_ url: URL, callbackScheme: String? = nil, ephemeral: Bool = true) async throws -> String {
    try await SignetVerification.present(url, callbackScheme: callbackScheme, ephemeral: ephemeral)
}
#endif
