import SwiftUI
import ServiceManagement

/// One controller for the whole app, so quitting/logging out can always restore normal sleep.
@MainActor let sharedController = SleepController()
@MainActor let sharedGuard = BurnInGuard(isActive: { sharedController.isOn })

@main
struct KeepAwakeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var controller = sharedController

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(controller)
        } label: {
            Image(systemName: controller.isOn ? "moon.zzz.fill" : "moon.zzz")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = sharedGuard   // start watching for idle before the window is ever opened
    }

    func applicationWillTerminate(_ notification: Notification) {
        sharedGuard.restore()
        sharedController.restoreNormalSleep()
    }
}

struct ContentView: View {
    @EnvironmentObject private var c: SleepController
    @ObservedObject private var burnIn = sharedGuard
    @StateObject private var kbd = KeyboardBacklight()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header, like Control Center modules
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text("KeepAwake").font(.headline)
                    Text(c.isOn ? L("Mac не уснёт, даже с закрытой крышкой", "Awake, even with the lid closed")
                                : L("Mac засыпает как обычно", "Mac sleeps as usual"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            // Main switch: a large circular toggle, Control Center style
            Button(action: c.toggle) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(c.isOn ? Color.accentColor : Color.primary.opacity(0.1))
                            .frame(width: 30, height: 30)
                        Image(systemName: c.isOn ? "moon.zzz.fill" : "moon.zzz")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(c.isOn ? Color.white : Color.primary)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("Не давать спать", "Keep Awake")).font(.system(size: 13, weight: .semibold))
                        Text(c.isOn ? L("Вкл.", "On") : L("Выкл.", "Off"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.06)))
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .animation(.easeInOut(duration: 0.2), value: c.isOn)

            // Options, grouped like System Settings rows
            VStack(spacing: 0) {
                row(L("Не гасить экран", "Keep Display On"), "sun.max.fill", .orange,
                    isOn: $c.keepDisplayOn)
                Divider().padding(.leading, 36)
                row(L("Защита от выгорания", "Burn-in Protection"), "shield.lefthalf.filled", .indigo,
                    isOn: $burnIn.enabled)
                if burnIn.enabled {
                    HStack {
                        Text(L("Мин. яркость через", "Minimum brightness after"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()
                        Spacer(minLength: 4)
                        Picker("", selection: $burnIn.delayMinutes) {
                            ForEach([1, 2, 5, 10], id: \.self) { Text(L("\($0) мин", "\($0) min")).tag($0) }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .fixedSize()
                    }
                    .padding(.leading, 34)
                    .padding(.bottom, 7)
                }
                if kbd.isAvailable {
                    Divider().padding(.leading, 36)
                    row(L("Подсветка клавиатуры", "Keyboard Backlight"), "light.max", .blue,
                        isOn: Binding(get: { kbd.isOn }, set: { kbd.setOn($0) }))
                }
                Divider().padding(.leading, 36)
                row(L("Открывать при входе", "Open at Login"), "power", .gray, isOn: $launchAtLogin)
            }
            .padding(.horizontal, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.06)))
            .onChange(of: launchAtLogin) { on in
                do {
                    if on { try SMAppService.mainApp.register() }
                    else { try SMAppService.mainApp.unregister() }
                } catch {
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }
            }

            if c.isOn && c.onBattery {
                Label(L("От батареи — выключится на \(c.lowBatteryCutoff)%",
                        "On battery — turns off at \(c.lowBatteryCutoff)%"),
                      systemImage: "battery.25")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if let e = c.lastError {
                Text(e)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            HStack {
                Button { About.reportBug(c, burnIn) } label: {
                    Label(L("Сообщить о баге", "Report a Bug"), systemImage: "ladybug")
                }
                Spacer()
                Button(L("Завершить", "Quit")) { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }

            HStack(spacing: 3) {
                Text(L("Автор:", "Made by"))
                Link(About.author, destination: About.authorURL)
                Spacer()
                Text(L("Версия \(About.version)", "Version \(About.version)"))
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 300)
        .onAppear { c.refresh(); kbd.refresh() }
    }

    private func row(_ title: String, _ icon: String, _ tint: Color, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(tint.gradient))
            Text(title).font(.system(size: 13))
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
        .padding(.vertical, 7)
    }
}
