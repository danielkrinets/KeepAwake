import AppKit

enum About {
    static let repoURL = URL(string: "https://github.com/danielkrinets/KeepAwake")!
    static let authorURL = URL(string: "https://github.com/danielkrinets")!
    static var author: String { L("Даниэль Кринец", "Daniel Krinets") }
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// Opens a pre-filled GitHub issue. Nothing is sent until the user submits it there.
    @MainActor
    static func reportBug(_ c: SleepController, _ guardian: BurnInGuard) {
        #if arch(arm64)
        let arch = "Apple Silicon"
        #else
        let arch = "Intel"
        #endif
        let body = """
        **\(L("Что случилось?", "What happened?"))**


        **\(L("Что должно было произойти?", "What did you expect?"))**


        ---
        KeepAwake \(version) · macOS \(ProcessInfo.processInfo.operatingSystemVersionString) · \(arch)
        On: \(c.isOn) · keep display on: \(c.keepDisplayOn) · burn-in protection: \(guardian.enabled), \(guardian.delayMinutes) min
        Displays: \(NSScreen.screens.count) · on battery: \(c.onBattery)
        Last error: \(c.lastError ?? "none")
        """
        var url = URLComponents(url: repoURL.appendingPathComponent("issues/new"), resolvingAgainstBaseURL: false)!
        url.queryItems = [URLQueryItem(name: "labels", value: "bug"),
                          URLQueryItem(name: "body", value: body)]
        if let url = url.url { NSWorkspace.shared.open(url) }
    }
}
