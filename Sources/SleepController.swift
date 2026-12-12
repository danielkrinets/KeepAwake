import AppKit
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

    /// Turn the keyboard backlight off while KeepAwake is on (remembered between launches).
    @Published var dimKeyboard: Bool = UserDefaults.standard.object(forKey: "dimKeyboard") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(dimKeyboard, forKey: "dimKeyboard")
            applyKeyboard()
        }
    }

    /// nil on Macs without a controllable keyboard backlight (e.g. desktops).
    let backlight = KeyboardBacklight()

    /// Turn KeepAwake off automatically when on battery at or below this level.
    let lowBatteryCutoff = 10

    private var idleAssertion: IOPMAssertionID = 0
    private var timer: Timer?

    private static let sudoersPath = "/etc/sudoers.d/keepawake"
    private static let sudoersRule =
        "%admin ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"

    init() {
        refresh()
        applyKeyboard()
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
        applyKeyboard()
    }

    private func applyKeyboard() {
        guard let backlight else { return }
        if isOn && dimKeyboard { backlight.turnOff() } else { backlight.restore() }
    }

    /// Called on quit: never leave the Mac unable to sleep.
    func restoreNormalSleep() {
        backlight?.restore()
        guard isOn else { return }
        _ = runPmset(false)
        releaseIdleAssertion()
    }

    // MARK: - State

    func refresh() {
        isOn = Self.readSleepDisabled()
        readBattery()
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

// MARK: - Problem reports

extension SleepController {
    static let repoURL = "https://github.com/danielkrinets/KeepAwake"

    /// Opens a pre-filled GitHub issue with everything needed to understand the problem.
    func reportProblem() {
        let info = ProcessInfo.processInfo
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        var arch = "unknown"
        #if arch(arm64)
        arch = "Apple Silicon"
        #elseif arch(x86_64)
        arch = "Intel"
        #endif
        let title = lastError.map { "Problem: \($0.prefix(60))" } ?? "Problem: "
        let body = """
        **What happened?**


        **What did you expect?**


        ---
        KeepAwake \(version) · macOS \(info.operatingSystemVersionString) · \(arch)
        KeepAwake on: \(isOn) · keyboard backlight control: \(backlight != nil) · dim keyboard: \(dimKeyboard)
        On battery: \(onBattery) · battery: \(batteryPercent.map { "\($0)%" } ?? "none")
        Sudo rule installed: \(FileManager.default.fileExists(atPath: "/etc/sudoers.d/keepawake"))
        Last error: \(lastError ?? "none")
        """
        var c = URLComponents(string: Self.repoURL + "/issues/new")!
        c.queryItems = [URLQueryItem(name: "title", value: title),
                        URLQueryItem(name: "body", value: body),
                        URLQueryItem(name: "labels", value: "bug")]
        if let url = c.url { NSWorkspace.shared.open(url) }
    }
}

/// Tiny two-language helper: Russian if the system prefers it, English otherwise.
func L(_ ru: String, _ en: String) -> String {
    (Locale.preferredLanguages.first ?? "en").hasPrefix("ru") ? ru : en
}
