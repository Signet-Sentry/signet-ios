import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Network)
import Network
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(CallKit) && os(iOS)
import CallKit
#endif

/// When the next update may go: at most one a second, and ten a session.
struct L {
    static let gap: TimeInterval = 1
    static let most = 10
    private(set) var sent = 0
    private(set) var last: Date?

    /// Seconds to wait before the next update may go; nil once the session has had all of them.
    func wait(_ now: Date) -> TimeInterval? {
        guard sent < L.most else { return nil }
        guard let last else { return 0 }
        return max(0, L.gap - now.timeIntervalSince(last))
    }

    mutating func took(_ now: Date) {
        sent += 1
        last = now
    }
}

/// The session `collect()` started, as it is watched: where its updates go and the answers last sent for it.
struct V {
    let request: URLRequest
    let appId: String
    let id: String
    let token: String
    var last: U?
    var limit = L()
}

/// Watches the session the last `collect()` started, and posts an update when an answer of the runtime probes changes.
actor W {
    static let shared = W()

    typealias Send = @Sendable (URLRequest) async -> Bool
    typealias Read = @Sendable () async -> (u: U, flags: Int)

    private let send: Send
    private let read: Read
    private var v: V?
    private var due = false
    private var listeners: [@Sendable () -> Void] = []
    private var o: O?

    init(send: @escaping Send = W.post, read: @escaping Read = W.fresh) {
        self.send = send
        self.read = read
    }

    func listen(_ callback: @escaping @Sendable () -> Void) { listeners.append(callback) }

    func start(_ session: V, observe: Bool = true) async {
        await stop()
        v = session
        guard observe else { return }
        let poke: @Sendable () -> Void = { [weak self] in Task { await self?.poke() } }
        let made = await MainActor.run { O(poke) }
        // Stopped, or started again, while the observers were being made: these are not wanted.
        if v?.id == session.id && o == nil { o = made } else { await MainActor.run { made.stop() } }
    }

    func stop() async {
        v = nil
        if let o {
            self.o = nil
            await MainActor.run { o.stop() }
        }
    }

    /// Something may have changed: read the answers again, once the limit allows, and post them when they differ from the last ones sent.
    func poke() async {
        guard let before = v, !due, let wait = before.limit.wait(Date()) else { return }
        due = true
        if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
        let now = await read()
        due = false
        // Stopped, or another collect started, while this one waited; or nothing changed.
        guard var s = v, s.id == before.id, now.u.state != s.last else { return }
        s.limit.took(Date())
        s.last = now.u.state
        v = s
        var req = s.request
        req.httpBody = try? JSONSerialization.data(withJSONObject: Signals.update(appId: s.appId, sessionId: s.id, token: s.token, u: now.u, flags: now.flags))
        if s.limit.wait(Date()) == nil { await stop() }
        // The listeners learn only that Signet took an update: never the verdict, never what changed.
        if await send(req) { for f in listeners { DispatchQueue.main.async(execute: f) } }
    }

    static let post: Send = { req in
        guard let (_, resp) = try? await URLSession.shared.data(for: req), let http = resp as? HTTPURLResponse else { return false }
        return (200..<300).contains(http.statusCode)
    }

    static let fresh: Read = {
        let ui = await MainActor.run { G.ui() }
        let k = Signals.c1()
        return (K.make(G.read(k, ui)), Signals.flags(k))
    }
}

/// The observers of a watched session, on the main thread: the network path (a VPN going up or down), screen capture, calls, and a
/// debugger, which nothing announces and is looked for every two seconds.
@MainActor
final class O {
    private var tokens: [NSObjectProtocol] = []
    private var timer: Timer?
    #if canImport(Network)
    private let path = NWPathMonitor()
    #endif
    #if canImport(CallKit) && os(iOS)
    private let calls = CXCallObserver()
    private let callDelegate: C
    #endif

    init(_ poke: @escaping @Sendable () -> Void) {
        #if canImport(CallKit) && os(iOS)
        callDelegate = C(poke)
        #endif
        #if canImport(Network)
        let first = B(true)   // the path as it is when watching starts is no change
        path.pathUpdateHandler = { _ in
            if first.v { first.v = false } else { poke() }
        }
        path.start(queue: DispatchQueue(label: "com.signetsentry.path"))
        #endif
        #if canImport(UIKit) && !os(watchOS)
        tokens.append(NotificationCenter.default.addObserver(forName: UIScreen.capturedDidChangeNotification, object: nil, queue: .main) { _ in poke() })
        #endif
        #if canImport(CallKit) && os(iOS)
        calls.setDelegate(callDelegate, queue: nil)
        #endif
        let attached = B(Signals.c1())
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            let now = Signals.c1()
            if now != attached.v { attached.v = now; poke() }
        }
    }

    func stop() {
        #if canImport(Network)
        path.cancel()
        #endif
        for t in tokens { NotificationCenter.default.removeObserver(t) }
        tokens = []
        #if canImport(CallKit) && os(iOS)
        calls.setDelegate(nil, queue: nil)
        #endif
        timer?.invalidate()
        timer = nil
    }
}

/// One flag, read and written from a single queue.
final class B: @unchecked Sendable {
    var v: Bool
    init(_ v: Bool) { self.v = v }
}

#if canImport(CallKit) && os(iOS)
final class C: NSObject, CXCallObserverDelegate {
    private let poke: @Sendable () -> Void
    init(_ poke: @escaping @Sendable () -> Void) { self.poke = poke }
    func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) { poke() }
}
#endif
