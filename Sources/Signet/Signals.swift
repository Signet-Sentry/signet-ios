import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Darwin)
import Darwin
#endif

struct Env {
    var model: String
    var osVersion: String
    var locale: String
    var language: String
    var timezone: String
    var tzOffset: Int
    var screenW: Int
    var screenH: Int
    var scale: Double
    var probe: Int
    var flags: Int
    var vendorId: String?
    var durableId: String?
    var durableIdSource: String?
    var u: U? = nil
    var l: [Double]? = nil
}

enum P {
    static let paths: [String] = [
        "L0FwcGxpY2F0aW9ucy9DeWRpYS5hcHA=",
        "L0xpYnJhcnkvTW9iaWxlU3Vic3RyYXRlL01vYmlsZVN1YnN0cmF0ZS5keWxpYg==",
        "L2Jpbi9iYXNo",
        "L3Vzci9zYmluL3NzaGQ=",
        "L2V0Yy9hcHQ=",
        "L3ByaXZhdGUvdmFyL2xpYi9hcHQ=",
    ].map { String(decoding: Data(base64Encoded: $0) ?? Data(), as: UTF8.self) }

    static func mask(simulator: Bool, exists: (String) -> Bool, canWrite: () -> Bool) -> Int {
        if simulator { return 0 }
        var m = 0
        for (i, p) in paths.enumerated() where exists(p) { m |= 1 << i }
        if canWrite() { m |= 1 << 6 }
        return m
    }

    static func w() -> Bool {
        let path = "/private/signet-\(UUID().uuidString)"
        do {
            try "x".write(toFile: path, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(atPath: path)
            return true
        } catch {
            return false
        }
    }
}

enum F {
    static func make(a: Bool, simulator: Bool, b: Bool) -> Int {
        (a ? 1 << 1 : 0) | (simulator ? 1 << 2 : 0) | (b ? 1 << 3 : 0)
    }
}

enum Signals {
    static let version = "1.0.0"

    static func userAgent() -> String {
        userAgent(osVersion: osVersion(), model: hardwareModel())
    }

    static func userAgent(osVersion: String, model: String) -> String {
        "Signet/\(version) (iOS \(osVersion); \(model))"
    }

    static func collectPayload(appId: String, facts f: Env) throws -> Data {
        try JSONSerialization.data(withJSONObject: body(appId: appId, facts: f), options: [])
    }

    static func facts(durable: DurableIdResult?, vendorId: String?, ui: (s: Bool?, w: Bool?) = G.ui(), location: Bool = true) -> Env {
        let sim = simulatorBuild()
        let s = screen()
        let debugger = c1()
        return Env(
            model: hardwareModel(),
            osVersion: osVersion(),
            locale: Locale.current.identifier,
            language: Locale.current.languageCode ?? "und",
            timezone: TimeZone.current.identifier,
            tzOffset: TimeZone.current.secondsFromGMT() / 60 * -1,
            screenW: s.w,
            screenH: s.h,
            scale: s.scale,
            probe: P.mask(simulator: sim, exists: { FileManager.default.fileExists(atPath: $0) }, canWrite: P.w),
            flags: flags(debugger),
            vendorId: vendorId,
            durableId: durable?.id,
            durableIdSource: durable?.source,
            u: K.make(G.read(debugger, ui)),
            l: location ? G.g10() : nil
        )
    }

    static func body(appId: String, facts f: Env) -> [String: Any] {
        var d: [String: Any] = [
            "m0": f.model,
            "m1": "ios",
            "m2": f.osVersion,
            "m3": f.locale,
            "b6": f.timezone,
            "b7": f.tzOffset,
            "b8": f.language,
            "c0": "iPhone",
            "c1": userAgent(osVersion: f.osVersion, model: f.model),
            "b5": [f.screenW, f.screenH, NSNull(), NSNull(), 24, f.scale] as [Any],
            "m9": f.probe,
            "n0": f.flags,
        ]
        if let vendor = f.vendorId {
            d["m4"] = vendor
        }
        if let id = f.durableId {
            d["m5"] = id
            d["m6"] = f.durableIdSource
        }
        f.u?.write(into: &d)
        if let l = f.l { d["f2"] = l }
        return [
            "v": 2,
            "platform": "ios",
            "app_id": appId,
            "d": d,
        ]
    }

    /// An update for a session being watched: its id and token, and in `r` the keys the runtime block is read from, read again now.
    static func update(appId: String, sessionId: String, token: String, u: U, flags: Int) -> [String: Any] {
        var r: [String: Any] = ["m1": "ios", "n0": flags]
        u.write(into: &r)
        return ["v": 2, "platform": "ios", "app_id": appId, "session_id": sessionId, "update_token": token, "r": r]
    }

    static func flags(_ debugger: Bool) -> Int { F.make(a: debugger, simulator: simulatorBuild(), b: c2()) }

    static func vendorId() -> String? {
        #if canImport(UIKit)
        return UIDevice.current.identifierForVendor?.uuidString
        #else
        return nil
        #endif
    }

    static func osVersion() -> String {
        #if canImport(UIKit)
        return UIDevice.current.systemVersion
        #else
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
        #endif
    }

    static func hardwareModel() -> String {
        #if canImport(Darwin)
        var size: Int = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        var buf = [CChar](repeating: 0, count: Int(size))
        sysctlbyname("hw.machine", &buf, &size, nil, 0)
        let model = String(cString: buf)
        if !model.isEmpty { return model }
        #endif
        #if canImport(UIKit)
        return UIDevice.current.model
        #else
        return "unknown"
        #endif
    }

    static func screen() -> (w: Int, h: Int, scale: Double) {
        #if canImport(UIKit)
        let b = UIScreen.main.bounds
        let scale = UIScreen.main.scale
        return (Int(b.width * scale), Int(b.height * scale), Double(scale))
        #else
        return (0, 0, 1)
        #endif
    }

    static func simulatorBuild() -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static func c2() -> Bool {
        guard let url = Bundle.main.appStoreReceiptURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    static func c1() -> Bool {
        #if canImport(Darwin)
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let rc = sysctl(&mib, u_int(mib.count), &info, &size, nil, 0)
        return rc == 0 && (info.kp_proc.p_flag & P_TRACED) != 0
        #else
        return false
        #endif
    }
}
