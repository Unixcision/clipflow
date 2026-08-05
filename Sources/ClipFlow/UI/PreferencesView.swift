import AppKit
import KeyboardShortcuts
import SwiftUI

struct PreferencesView: View {
    @State private var launchAtLogin: Bool = LaunchAtLogin.isEnabled

    var body: some View {
        TabView {
            shortcutsTab
                .tabItem { Label(L10n.prefsShortcuts, systemImage: "keyboard") }
            generalTab
                .tabItem { Label(L10n.prefsGeneral, systemImage: "gearshape") }
        }
        .frame(width: 480, height: 360)
        .padding()
    }

    private var shortcutsTab: some View {
        Form {
            Section(L10n.prefsClipboardHistory) {
                KeyboardShortcuts.Recorder(L10n.prefsOpenHistory, name: .toggleHistory)
            }
            Section(L10n.prefsScreenshots) {
                KeyboardShortcuts.Recorder(L10n.prefsSelection, name: .captureSelection)
                KeyboardShortcuts.Recorder(L10n.prefsFullScreen, name: .captureFullScreen)
                KeyboardShortcuts.Recorder(L10n.prefsWindow, name: .captureWindow)
                KeyboardShortcuts.Recorder(L10n.prefsCaptureText, name: .captureText)
            }
            Section {
                Text(L10n.prefsShortcutWarning)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Button(L10n.prefsOpenSystemSettings) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var generalTab: some View {
        Form {
            Section(L10n.prefsStartup) {
                Toggle(L10n.prefsLaunchAtLogin, isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        LaunchAtLogin.isEnabled = newValue
                    }
            }
            Section(L10n.prefsAbout) {
                LabeledContent(L10n.prefsVersion, value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                LabeledContent(L10n.prefsData) {
                    Button(L10n.prefsShowInFinder) {
                        let fm = FileManager.default
                        if let url = try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                appropriateFor: nil, create: false) {
                            NSWorkspace.shared.open(url.appendingPathComponent("ClipFlow"))
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

@MainActor
final class PreferencesWindowController {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 360),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            win.title = L10n.prefsWindowTitle
            win.isReleasedWhenClosed = false
            win.contentView = NSHostingView(rootView: PreferencesView())
            win.center()
            window = win
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
