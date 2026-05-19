import AppKit
import KeyboardShortcuts
import SwiftUI

struct PreferencesView: View {
    @State private var launchAtLogin: Bool = LaunchAtLogin.isEnabled

    var body: some View {
        TabView {
            shortcutsTab
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 480, height: 360)
        .padding()
    }

    private var shortcutsTab: some View {
        Form {
            Section("Clipboard history") {
                KeyboardShortcuts.Recorder("Open history:", name: .toggleHistory)
            }
            Section("Screenshots") {
                KeyboardShortcuts.Recorder("Selection:", name: .captureSelection)
                KeyboardShortcuts.Recorder("Full screen:", name: .captureFullScreen)
                KeyboardShortcuts.Recorder("Window:", name: .captureWindow)
            }
            Section {
                Text("⚠️ Si usas los atajos por defecto de captura (⌘⇧3, ⌘⇧4, ⌘⇧5), debes desactivar los atajos nativos de macOS en Ajustes del Sistema > Teclado > Shortcuts > Screenshots, para evitar conflictos.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Button("Open System Settings") {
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
            Section("Startup") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        LaunchAtLogin.isEnabled = newValue
                    }
            }
            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                LabeledContent("Data") {
                    Button("Show in Finder") {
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
            win.title = "ClipFlow Preferences"
            win.isReleasedWhenClosed = false
            win.contentView = NSHostingView(rootView: PreferencesView())
            win.center()
            window = win
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
