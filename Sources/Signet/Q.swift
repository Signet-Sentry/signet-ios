import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Darwin)
import Darwin
#endif
#if canImport(MachO)
import MachO
#endif
#if canImport(CFNetwork)
import CFNetwork
#endif
#if canImport(CoreLocation)
import CoreLocation
#endif
#if canImport(CallKit) && os(iOS)
import CallKit
#endif
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

struct Q {
    var i: [String]?
    var t: Bool?
    var e: String?
    var k: Bool?
    var v: Data?
    var u: String?
    var x: [String: Any]?
    var s: Bool?
    var l: Bool?
    var c: Date?
    var n: Date
    var a: Bool? = nil
    var o: Bool? = nil
    var w: Bool? = nil
    var m: Bool? = nil
}

struct U: Equatable {
    var h: Int
    var r: Int
    var y: Int
    var z: Int?
    var d: Double?
    var f: Double?

    /// The answers alone, without the ages that grow by themselves: what says whether anything changed.
    var state: U { U(h: h, r: r, y: y, z: z) }

    func write(into o: inout [String: Any]) {
        o["n2"] = h
        o["n3"] = r
        o["n4"] = y
        if let z { o["n5"] = z }
        if let d { o["n9"] = d }
        if let f { o["o0"] = f }
    }
}

enum K {
    static func s(_ v: String) -> String { String(decoding: Data(base64Encoded: v) ?? Data(), as: UTF8.self) }

    static let a: [String] = ["RnJpZGFHYWRnZXQ=", "ZnJpZGEtYWdlbnQ=", "bGliY3ljcmlwdA==", "c3Vic3RyYXRl", "VHdlYWtJbmplY3Q=", "ZWxsZWtpdA=="].map { s($0).lowercased() }
    static let b = s("RFlMRF9JTlNFUlRfTElCUkFSSUVT")
    static let c: [String] = ["L0RldmVsb3Blci8=", "bGliTWFpblRocmVhZENoZWNrZXI=", "bGliVmlld0RlYnVnZ2VyU3VwcG9ydA==", "bGliQmFja3RyYWNlUmVjb3JkaW5n",
                              "bGliUlBBQw==", "bGliTG9nUmVkaXJlY3Q=", "bGliY2xhbmdfcnQu"].map(s)
    static let d: [String] = ["dXR1bg==", "aXBzZWM=", "cHBw", "dGFw", "dHVu"].map(s)
    static let e: [String] = ["SFRUUEVuYWJsZQ==", "SFRUUFNFbmFibGU=", "U09DS1NFbmFibGU=", "UHJveHlBdXRvQ29uZmlnRW5hYmxl"].map(s)
    static let f = s("X19TQ09QRURfXw==")
    static let g = (s("RW50aXRsZW1lbnRz"), s("Z2V0LXRhc2stYWxsb3c="), s("YXBwbGljYXRpb24taWRlbnRpZmllcg=="), s("UHJvdmlzaW9uc0FsbERldmljZXM="))
    static let h = (s("ZW1iZWRkZWQ="), s("bW9iaWxlcHJvdmlzaW9u"))
    static let j = (s("MTI3LjAuMC4x"), UInt16(s("MjcwNDI=")) ?? 0)
    static let k = (Data(s("PD94bWw=").utf8), Data(s("PC9wbGlzdD4=").utf8))

    static func m1(_ names: [String]) -> Int {
        var m = 0
        for name in names {
            let n = name.lowercased()
            for (i, x) in a.enumerated() where n.contains(x) { m |= 1 << i }
        }
        return m
    }

    static func m2(_ v: String?) -> Bool {
        guard let v else { return false }
        return v.split(separator: ":").contains { p in
            !p.trimmingCharacters(in: .whitespaces).isEmpty && !c.contains { p.contains($0) }
        }
    }

    static func m3(_ i: [String]?, _ t: Bool?, _ e: String?) -> Int {
        var m = i.map(m1) ?? 0
        if t == true { m |= 1 << 6 }
        if m2(e) { m |= 1 << 7 }
        return m
    }

    static func m4(_ v: Data) -> [String: Any]? {
        guard let a = v.range(of: k.0), let b = v.range(of: k.1, in: a.lowerBound..<v.endIndex) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: v.subdata(in: a.lowerBound..<b.upperBound), options: [], format: nil)) as? [String: Any]
    }

    static func m5(_ p: String, _ u: String) -> Bool {
        guard let dot = p.firstIndex(of: ".") else { return false }
        let w = String(p[p.index(after: dot)...])
        if w == "*" { return true }
        if w.hasSuffix("*") { return u.hasPrefix(String(w.dropLast())) }
        return w == u
    }

    static func m6(_ v: Any?) -> Bool { (v as? NSNumber)?.boolValue ?? (v as? Bool) ?? false }

    static func m7(_ x: [String: Any]) -> (Bool, Bool) {
        let names = (x[f] as? [String: Any])?.keys.map { $0.lowercased() } ?? []
        return (names.contains { n in d.contains { n.hasPrefix($0) } }, e.contains { m6(x[$0]) })
    }

    /// [latitude, longitude, accuracy in metres, age in milliseconds]; nil when the accuracy is unknown (Core Location gives a negative one)
    /// or the fix is older than 15 minutes, which Signet would not use.
    static func m9(_ lat: Double, _ lng: Double, _ accuracy: Double, _ at: Date, _ now: Date) -> [Double]? {
        guard accuracy > 0, now.timeIntervalSince(at) <= 900 else { return nil }
        return [lat, lng, accuracy, (now.timeIntervalSince(at) * 1000).rounded()]
    }

    static func m8(_ from: Date?, _ now: Date) -> Double? {
        guard let from, now >= from else { return nil }
        return (now.timeIntervalSince(from) / 864).rounded() / 100
    }

    static func make(_ q: Q) -> U {
        var r = 0, y = 0
        func put(_ bit: Int, _ v: Bool?) {
            guard let v else { return }
            r |= bit
            if v { y |= bit }
        }
        let p = q.v.flatMap(m4)
        let ent = p?[g.0] as? [String: Any]
        put(1, q.k)
        put(2, q.v == nil ? false : p == nil ? nil : m6(ent?[g.1]))
        put(4, q.v == nil ? false : p == nil ? nil : !m6(p?[g.3]))
        put(16, q.l)
        if let x = q.x {
            let (a, b) = m7(x)
            put(32, a)
            put(64, b)
        }
        put(128, q.s)
        put(256, q.a)
        put(512, q.o)
        put(1024, q.w)
        put(2048, q.m)
        var z: Int?
        if let w = ent?[g.2] as? String, let u = q.u { z = m5(w, u) ? 0 : 1 << 2 }
        return U(h: m3(q.i, q.t, q.e), r: r, y: y, z: z, d: m8(q.c, q.n), f: nil)
    }
}

enum G {
    /// The facts UIKit gives only on the main thread: whether the screen is captured, and the battery (which switches battery monitoring
    /// on and back). `collect()` reads them there and passes them in.
    static func ui() -> (s: Bool?, w: Bool?) { (g4(), g9()) }

    static func read(_ k: Bool, _ ui: (s: Bool?, w: Bool?) = ui()) -> Q {
        Q(
            i: g1(),
            t: g2(),
            e: ProcessInfo.processInfo.environment[K.b],
            k: k,
            v: Bundle.main.url(forResource: K.h.0, withExtension: K.h.1).flatMap { try? Data(contentsOf: $0) },
            u: Bundle.main.bundleIdentifier,
            x: g3(),
            s: ui.s,
            l: g5(),
            c: g6(),
            n: Date(),
            a: g7(),
            o: g8(),
            w: ui.w,
            m: ProcessInfo.processInfo.isiOSAppOnMac
        )
    }

    static func g1() -> [String]? {
        #if canImport(MachO)
        let n = _dyld_image_count()
        guard n > 0 else { return nil }
        return (0..<n).compactMap { _dyld_get_image_name($0).map { String(cString: $0) } }
        #else
        return nil
        #endif
    }

    static func g2() -> Bool? {
        #if canImport(Darwin)
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        var a = sockaddr_in()
        a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        a.sin_family = sa_family_t(AF_INET)
        a.sin_port = K.j.1.bigEndian
        a.sin_addr.s_addr = inet_addr(K.j.0)
        let rc = withUnsafePointer(to: &a) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        if rc == 0 { return true }
        return errno == ECONNREFUSED ? false : nil
        #else
        return nil
        #endif
    }

    static func g3() -> [String: Any]? {
        #if canImport(CFNetwork)
        return CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any]
        #else
        return nil
        #endif
    }

    static func g4() -> Bool? {
        #if canImport(UIKit) && !os(watchOS)
        return UIScreen.main.isCaptured
        #else
        return nil
        #endif
    }

    #if canImport(CoreLocation) && os(iOS)
    /// The last position Core Location already holds, only while the app has location permission. Never a request for one.
    static func g0() -> CLLocation? {
        let m = CLLocationManager()
        switch m.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: return m.location
        default: return nil
        }
    }
    #endif

    static func g5() -> Bool? {
        #if canImport(CoreLocation) && os(iOS)
        guard let f = g0() else { return nil }
        return f.sourceInformation?.isSimulatedBySoftware ?? false
        #else
        return nil
        #endif
    }

    /// That position as Signet takes it (see `K.m9`), or nil without permission or a position.
    static func g10(_ now: Date = Date()) -> [Double]? {
        #if canImport(CoreLocation) && os(iOS)
        guard let f = g0() else { return nil }
        return K.m9(f.coordinate.latitude, f.coordinate.longitude, f.horizontalAccuracy, f.timestamp, now)
        #else
        return nil
        #endif
    }

    static func g7() -> Bool? {
        #if canImport(CallKit) && os(iOS)
        return CXCallObserver().calls.contains { !$0.hasEnded }
        #else
        return nil
        #endif
    }

    static func g8() -> Bool? {
        #if canImport(LocalAuthentication)
        var e: NSError?
        if LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) { return true }
        return e?.code == LAError.passcodeNotSet.rawValue ? false : nil
        #else
        return nil
        #endif
    }

    static func g9() -> Bool? {
        #if canImport(UIKit) && os(iOS)
        let d = UIDevice.current, was = d.isBatteryMonitoringEnabled
        d.isBatteryMonitoringEnabled = true
        defer { d.isBatteryMonitoringEnabled = was }
        switch d.batteryState {
        case .full: return true
        case .charging, .unplugged: return false
        default: return nil
        }
        #else
        return nil
        #endif
    }

    static func g6() -> Date? {
        guard let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        return (try? FileManager.default.attributesOfItem(atPath: d.path))?[.creationDate] as? Date
    }
}
