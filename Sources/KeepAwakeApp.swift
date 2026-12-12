import SwiftUI
import ServiceManagement

/// One controller for the whole app, so quitting/logging out can always restore normal sleep.
@MainActor let sharedController = SleepController()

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
    func applicationWillTerminate(_ notification: Notification) {
        sharedController.restoreNormalSleep()
    }
}

struct ContentView: View {
    @EnvironmentObject private var c: SleepController
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)

            Text("KeepAwake")
                .font(.system(size: 17, weight: .semibold, design: .rounded))

            Button(action: c.toggle) {
                HStack(spacing: 8) {
                    Image(systemName: c.isOn ? "moon.zzz.fill" : "moon.zzz")
                    Text(c.isOn ? L("Mac не уснёт", "Staying awake")
                                : L("Не давать спать", "Keep awake"))
                }
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    Capsule().fill(c.isOn
                        ? AnyShapeStyle(LinearGradient(colors: [Color(red: 0.49, green: 0.31, blue: 0.88),
                                                                 Color(red: 0.18, green: 0.70, blue: 0.63)],
                                                        startPoint: .leading, endPoint: .trailing))
                        : AnyShapeStyle(Color.secondary.opacity(0.18)))
                )
                .foregroundStyle(c.isOn ? Color.white : Color.primary)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .animation(.easeInOut(duration: 0.2), value: c.isOn)

            Text(c.isOn ? L("Даже с закрытой крышкой", "Even with the lid closed")
                        : L("Mac засыпает как обычно", "Mac sleeps as usual"))
                .font(.callout)
                .foregroundStyle(.secondary)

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
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L("Сообщить о проблеме", "Report this problem"), action: c.reportProblem)
                    .buttonStyle(.link)
                    .font(.caption)
            }

            Divider()

            if c.backlight != nil {
                Toggle(isOn: $c.dimKeyboard) {
                    Label(L("Гасить подсветку клавиатуры", "Turn off keyboard light"),
                          systemImage: "light.max")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                Toggle(L("При входе", "Open at login"), isOn: $launchAtLogin)
                    .toggleStyle(.checkbox)
                    .font(.caption)
                    .onChange(of: launchAtLogin) { on in
                        do {
                            if on { try SMAppService.mainApp.register() }
                            else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
                Spacer()
                Button(action: c.reportProblem) {
                    Image(systemName: "exclamationmark.bubble")
                }
                .buttonStyle(.borderless)
                .help(L("Сообщить о проблеме на GitHub", "Report a problem on GitHub"))
                Button(L("Выйти", "Quit")) {
                    c.restoreNormalSleep()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
        }
        .padding(18)
        .frame(width: 260)
        .onAppear { c.refresh() }
    }
}
