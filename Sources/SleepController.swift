import Foundation
import IOKit.ps
import IOKit.pwr_mgt

/// Keeps the Mac awake — including with the lid closed — using `pmset disablesleep`.
///
/// `pmset -a disablesleep` is the only switch macOS offers that survives closing the lid,
/// and it needs root. On first use KeepAwake asks for the admin password once and installs
/// a narrow sudoers rule that allows exactly two commands:
///   /usr/bin/pmset -a disablesleep 0
///   /usr/bin/pmset -a disablesleep 1
/// After that, switching on and off is instant and needs no password.
@MainActor
final class SleepController: ObservableObject {
    @Published private(set) var isOn = false
    @Published private(set) var onBattery = false
    @Published private(set) var batteryPercent: Int?
    @Published var lastError: String?

    /// Also keep the display from dimming while KeepAwake is on (lid open).
    @Published var keepDisplayOn = UserDefaults.standard.bool(forKey: "keepDisplayOn") {
        didSet {
            UserDefaults.standard.set(keepDisplayOn, forKey: "keepDisplayOn")
            syncDisplayAssertion()
        }
    }
    private var displayAssertion: IOPMAssertionID = 0

    /// Turn KeepAwake off automatically when on battery at or below this level.
    let lowBatteryCutoff = 10

    private var idleAssertion: IOPMAssertionID = 0
    private var timer: Timer?

    private static let sudoersPath = "/etc/sudoers.d/keepawake"
    private static let sudoersRule =
        "%admin ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    // MARK: - Public

    func toggle() { setOn(!isOn) }

    func setOn(_ on: Bool) {
        lastError = nil
        if runPmset(on) || installRuleAndRun(on) {
            on ? holdIdleAssertion() : releaseIdleAssertion()
        }
        refresh()
    }

    /// Called on quit: never leave the Mac unable to sleep.
    func restoreNormalSleep() {
        releaseDisplayAssertion()
        guard isOn else { return }
        _ = runPmset(false)
        releaseIdleAssertion()
    }

    // MARK: - State

    func refresh() {
        isOn = Self.readSleepDisabled()
        readBattery()
        syncDisplayAssertion()
    }

    private func tick() {
        refresh()
        if isOn, onBattery, let p = batteryPercent, p <= lowBatteryCutoff {
            setOn(false)
            lastError = L("Батарея \(p)% — KeepAwake выключен, чтобы Mac не разрядился.",
                          "Battery at \(p)% — KeepAwake turned off to protect your Mac.")
        }
    }

    private static func readSleepDisabled() -> Bool {
        guard let out = shell("/usr/bin/pmset", ["-g"]).output else { return false }
        for line in out.split(separator: "\n") {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if parts.count >= 2, parts[0] == "SleepDisabled" { return parts[1] == "1" }
        }
        return false
    }

    private func readBattery() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            onBattery = false; batteryPercent = nil; return
        }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            batteryPercent = d[kIOPSCurrentCapacityKey] as? Int
            onBattery = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSBatteryPowerValue
            return
        }
        onBattery = false; batteryPercent = nil   // desktop Mac without a battery
    }

    // MARK: - Switching

    /// Fast path: works without a password once the sudoers rule is installed.
    private func runPmset(_ on: Bool) -> Bool {
        Self.shell("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", on ? "1" : "0"]).status == 0
    }

    /// First run: one admin prompt installs the rule (validated with visudo) and applies the setting.
    private func installRuleAndRun(_ on: Bool) -> Bool {
        let script = """
        tmp=$(/usr/bin/mktemp) && \
        /bin/echo '\(Self.sudoersRule)' > "$tmp" && \
        /usr/sbin/visudo -cf "$tmp" >/dev/null && \
        /usr/bin/install -m 0440 -o root -g wheel "$tmp" \(Self.sudoersPath); \
        /bin/rm -f "$tmp"; \
        /usr/bin/pmset -a disablesleep \(on ? "1" : "0")
        """
        let escaped = script
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let prompt = L("KeepAwake нужен пароль один раз, чтобы управлять сном Mac.",
                       "KeepAwake needs your password once to control sleep.")
        let source = "do shell script \"\(escaped)\" with prompt \"\(prompt)\" with administrator privileges"

        var err: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&err)
        if let err, (err[NSAppleScript.errorNumber] as? Int) != -128 {   // -128 = user cancelled
            lastError = err[NSAppleScript.errorMessage] as? String
        }
        return err == nil
    }

    // Belt and braces: also block idle sleep through the normal power API while on.
    private func holdIdleAssertion() {
        guard idleAssertion == 0 else { return }
        IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleSystemSleep as CFString,
                                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                    "KeepAwake" as CFString, &idleAssertion)
    }

    private func releaseIdleAssertion() {
        guard idleAssertion != 0 else { return }
        IOPMAssertionRelease(idleAssertion)
        idleAssertion = 0
    }

    private func syncDisplayAssertion() {
        if isOn && keepDisplayOn {
            guard displayAssertion == 0 else { return }
            IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString,
                                        IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                        "KeepAwake (display)" as CFString, &displayAssertion)
        } else {
            releaseDisplayAssertion()
        }
    }

    private func releaseDisplayAssertion() {
        guard displayAssertion != 0 else { return }
        IOPMAssertionRelease(displayAssertion)
        displayAssertion = 0
    }

    // MARK: - Helpers

    @discardableResult
    private static func shell(_ path: String, _ args: [String]) -> (status: Int32, output: String?) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe()
        do { try p.run() } catch { return (-1, nil) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(data: data, encoding: .utf8))
    }
}

/// Tiny two-language helper: Russian if the system prefers it, English otherwise.
func L(_ ru: String, _ en: String) -> String {
    (Locale.preferredLanguages.first ?? "en").hasPrefix("ru") ? ru : en
}
