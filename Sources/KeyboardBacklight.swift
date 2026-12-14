import Foundation
import ObjectiveC

/// Built-in keyboard backlight via the system CoreBrightness framework (no extra tools).
@MainActor
final class KeyboardBacklight: ObservableObject {
    @Published private(set) var isAvailable = false
    @Published private(set) var isOn = false

    private var client: NSObject?
    private var keyboardID: UInt64 = 0
    private var lastLevel: Float = UserDefaults.standard.object(forKey: "kbdLastLevel") as? Float ?? 0.5

    private typealias GetFn = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias SetFn = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool

    init() {
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW) != nil,
              let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return }
        let c = cls.init()
        guard let ids = c.perform(NSSelectorFromString("copyKeyboardBacklightIDs"))?
                .takeRetainedValue() as? [NSNumber], let first = ids.first else { return }
        client = c
        keyboardID = first.uint64Value
        isAvailable = true
        refresh()
    }

    func refresh() {
        guard let level = brightness() else { return }
        isOn = level > 0.01
    }

    func setOn(_ on: Bool) {
        if on {
            setBrightness(max(lastLevel, 0.1))
        } else {
            if let level = brightness(), level > 0.01 {
                lastLevel = level
                UserDefaults.standard.set(level, forKey: "kbdLastLevel")
            }
            setBrightness(0)
        }
        refresh()
    }

    private func brightness() -> Float? {
        guard let c = client else { return nil }
        let sel = NSSelectorFromString("brightnessForKeyboard:")
        guard let m = class_getInstanceMethod(type(of: c), sel) else { return nil }
        return unsafeBitCast(method_getImplementation(m), to: GetFn.self)(c, sel, keyboardID)
    }

    private func setBrightness(_ value: Float) {
        guard let c = client else { return }
        let sel = NSSelectorFromString("setBrightness:forKeyboard:")
        guard let m = class_getInstanceMethod(type(of: c), sel) else { return }
        _ = unsafeBitCast(method_getImplementation(m), to: SetFn.self)(c, sel, value, keyboardID)
    }
}
