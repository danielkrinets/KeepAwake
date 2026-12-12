import Foundation

/// Turns the built-in keyboard backlight off and back on.
///
/// macOS has no public API for this, so it uses `KeyboardBrightnessClient`
/// from the private CoreBrightness framework (the same one Control Center uses).
/// Every call is looked up at runtime: if Apple changes it, the feature simply
/// disappears instead of crashing.
final class KeyboardBacklight {
    private let client: NSObject
    private let ids: [UInt64]

    /// What the keyboard looked like before we turned it off, so it can be restored exactly.
    private var saved: [UInt64: (level: Float, auto: Bool)] = [:]

    init?() {
        _ = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY)
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = cls.init()

        let copyIDs = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard client.responds(to: copyIDs),
              let list = client.perform(copyIDs)?.takeRetainedValue() as? [NSNumber],
              !list.isEmpty else { return nil }

        self.client = client
        self.ids = list.map { $0.uint64Value }

        for name in ["brightnessForKeyboard:", "setBrightness:forKeyboard:",
                     "isAutoBrightnessEnabledForKeyboard:", "enableAutoBrightness:forKeyboard:"] {
            guard client.responds(to: NSSelectorFromString(name)) else { return nil }
        }
    }

    var isOff: Bool { !saved.isEmpty }

    func turnOff() {
        guard saved.isEmpty else { return }
        for id in ids {
            saved[id] = (brightness(id), isAuto(id))
            setAuto(false, id)
            setBrightness(0, id)
        }
    }

    func restore() {
        for (id, s) in saved {
            setBrightness(s.level, id)
            setAuto(s.auto, id)
        }
        saved.removeAll()
    }

    // MARK: - Runtime calls

    private func imp<T>(_ name: String, as type: T.Type) -> T {
        unsafeBitCast(client.method(for: NSSelectorFromString(name)), to: type)
    }

    private func brightness(_ id: UInt64) -> Float {
        typealias F = @convention(c) (NSObject, Selector, UInt64) -> Float
        return imp("brightnessForKeyboard:", as: F.self)(client, NSSelectorFromString("brightnessForKeyboard:"), id)
    }

    private func setBrightness(_ v: Float, _ id: UInt64) {
        typealias F = @convention(c) (NSObject, Selector, Float, UInt64) -> Bool
        _ = imp("setBrightness:forKeyboard:", as: F.self)(client, NSSelectorFromString("setBrightness:forKeyboard:"), v, id)
    }

    private func isAuto(_ id: UInt64) -> Bool {
        typealias F = @convention(c) (NSObject, Selector, UInt64) -> Bool
        return imp("isAutoBrightnessEnabledForKeyboard:", as: F.self)(client, NSSelectorFromString("isAutoBrightnessEnabledForKeyboard:"), id)
    }

    private func setAuto(_ on: Bool, _ id: UInt64) {
        typealias F = @convention(c) (NSObject, Selector, Bool, UInt64) -> Bool
        _ = imp("enableAutoBrightness:forKeyboard:", as: F.self)(client, NSSelectorFromString("enableAutoBrightness:forKeyboard:"), on, id)
    }
}
