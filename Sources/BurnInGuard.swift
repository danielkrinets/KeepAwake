import AppKit
import IOKit.pwr_mgt

/// Protects displays from burn-in: when nobody touches the Mac for a while, every display
/// goes to minimum brightness, and comes back on the first key press or mouse move.
///
/// - Displays macOS can control (built-in, Apple external): real backlight brightness,
///   through the private DisplayServices framework, looked up at runtime.
/// - Every other monitor: a nearly black click-through window on top of everything.
///   It works over any cable or dock and disappears by itself if the app ever crashes.
@MainActor
final class BurnInGuard: ObservableObject {
    @Published var enabled = UserDefaults.standard.object(forKey: "burnInGuard") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "burnInGuard"); tick() }
    }
    /// Minutes without input before dimming.
    @Published var delayMinutes = UserDefaults.standard.object(forKey: "burnInDelay") as? Int ?? 2 {
        didSet { UserDefaults.standard.set(delayMinutes, forKey: "burnInDelay") }
    }

    private(set) var isDimmed = false
    private let isActive: @MainActor () -> Bool
    private var idleLimit: TimeInterval { TimeInterval(delayMinutes * 60) }

    /// The smallest step that still leaves the picture visible (0 switches the backlight off).
    private static let minimum: Float = 1.0 / 64
    private static let overlayOpacity = 0.92
    private static let savedKey = "burnInSavedBrightness"

    /// Original brightness by display UUID. Persisted, so a crash can't leave a display dark.
    private var saved: [String: Float] {
        get { (UserDefaults.standard.dictionary(forKey: Self.savedKey) as? [String: Double] ?? [:]).mapValues { Float($0) } }
        set { UserDefaults.standard.set(newValue.mapValues { Double($0) }, forKey: Self.savedKey) }
    }
    private var overlays: [CGDirectDisplayID: NSWindow] = [:]
    private var timer: Timer?
    private var forced: Date?   // set by "Dim now"; lasts until the next input

    init(isActive: @escaping @MainActor () -> Bool) {
        self.isActive = isActive
        restoreBrightness()   // left over from a crash, if any
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let idle = Self.secondsSinceInput()
        if let since = forced {
            // The click that asked for it is input too, so give the hand a moment to let go.
            if Date().timeIntervalSince(since) < 2 || idle >= Date().timeIntervalSince(since) - 2 { dim(); return }
            forced = nil
        }
        if enabled, isActive(), idle >= idleLimit {
            // Don't darken a film or a call: those apps ask macOS to keep the display on.
            if isDimmed || !Self.otherAppKeepsDisplayOn() { dim() }
        } else {
            restore()
        }
    }

    /// Manual dimming, whether or not Keep Awake is on.
    func dimNow() {
        forced = Date()
        dim()
    }

    /// Safe to call repeatedly: also picks up monitors plugged in while dimmed.
    func dim() {
        isDimmed = true
        let screens = NSScreen.screens
        var present = Set<CGDirectDisplayID>()
        for screen in screens {
            guard let id = screen.displayID else { continue }
            present.insert(id)
            if !dimBacklight(id) { showOverlay(id, on: screen) }
        }
        for id in overlays.keys where !present.contains(id) {
            overlays.removeValue(forKey: id)?.orderOut(nil)
        }
    }

    func restore() {
        isDimmed = false
        overlays.values.forEach { $0.orderOut(nil) }
        overlays.removeAll()
        restoreBrightness()
    }

    // MARK: - Backlight

    private func dimBacklight(_ id: CGDirectDisplayID) -> Bool {
        guard let uuid = Self.uuid(id), let level = DisplayServices.brightness(id) else { return false }
        if level <= Self.minimum + 0.001 { return true }
        if saved[uuid] == nil { saved[uuid] = level }
        if DisplayServices.setBrightness(Self.minimum, id) { return true }
        saved[uuid] = nil
        return false
    }

    /// A display that is off or unplugged stays in `saved` and is restored when it returns.
    private func restoreBrightness() {
        let pending = saved
        guard !pending.isEmpty else { return }
        for screen in NSScreen.screens {
            guard let id = screen.displayID, let uuid = Self.uuid(id), let level = pending[uuid] else { continue }
            if DisplayServices.setBrightness(level, id) { saved[uuid] = nil }
        }
    }

    // MARK: - Overlay

    private func showOverlay(_ id: CGDirectDisplayID, on screen: NSScreen) {
        if let window = overlays[id] {
            if window.frame != screen.frame { window.setFrame(screen.frame, display: true) }
            return
        }
        let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = .black
        window.alphaValue = Self.overlayOpacity
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        overlays[id] = window
    }

    // MARK: - System state

    private static func secondsSinceInput() -> TimeInterval {
        // Hardware events only, so scripts and agents clicking around don't count as a person.
        let any = CGEventType(rawValue: ~0)!
        return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: any)
    }

    private static func otherAppKeepsDisplayOn() -> Bool {
        var ref: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&ref) == kIOReturnSuccess,
              let all = ref?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        let displayTypes = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
        return all.contains { pid, assertions in
            pid.int32Value != getpid() && assertions.contains {
                displayTypes.contains($0[kIOPMAssertionTypeKey] as? String ?? "")
                    && ($0[kIOPMAssertionLevelKey] as? Int ?? 0) != 0
            }
        }
    }

    private static func uuid(_ id: CGDirectDisplayID) -> String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String?
    }
}

private extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

/// Runtime access to the framework behind the brightness keys. Returns nil/false when unsupported.
enum DisplayServices {
    private typealias CanFn = @convention(c) (CGDirectDisplayID) -> Bool
    private typealias GetFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let s = dlsym(handle, name) else { return nil }
        return unsafeBitCast(s, to: type)
    }

    static func brightness(_ id: CGDirectDisplayID) -> Float? {
        guard let can = symbol("DisplayServicesCanChangeBrightness", as: CanFn.self), can(id),
              let get = symbol("DisplayServicesGetBrightness", as: GetFn.self) else { return nil }
        var value: Float = 0
        return get(id, &value) == 0 ? value : nil
    }

    static func setBrightness(_ value: Float, _ id: CGDirectDisplayID) -> Bool {
        guard let set = symbol("DisplayServicesSetBrightness", as: SetFn.self) else { return false }
        return set(id, value) == 0
    }
}
