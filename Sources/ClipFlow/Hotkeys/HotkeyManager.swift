import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let toggleHistory = Self("toggleHistory", default: .init(.v, modifiers: [.command, .control]))
    static let captureSelection = Self("captureSelection", default: .init(.four, modifiers: [.command, .shift]))
    static let captureFullScreen = Self("captureFullScreen", default: .init(.three, modifiers: [.command, .shift]))
    static let captureWindow = Self("captureWindow", default: .init(.five, modifiers: [.command, .shift]))
    /// Select a region and copy its text — no image. ⌘⇧2 keeps it alongside the
    /// other capture shortcuts and is not taken by the system.
    static let captureText = Self("captureText", default: .init(.two, modifiers: [.command, .shift]))
}

@MainActor
final class HotkeyManager {
    var onToggleHistory: (() -> Void)?
    var onCaptureSelection: (() -> Void)?
    var onCaptureFullScreen: (() -> Void)?
    var onCaptureWindow: (() -> Void)?
    var onCaptureText: (() -> Void)?

    func register() {
        let toggleStr = KeyboardShortcuts.getShortcut(for: .toggleHistory)?.description ?? "(sin atajo)"
        let selStr = KeyboardShortcuts.getShortcut(for: .captureSelection)?.description ?? "(sin atajo)"
        let fullStr = KeyboardShortcuts.getShortcut(for: .captureFullScreen)?.description ?? "(sin atajo)"
        let winStr = KeyboardShortcuts.getShortcut(for: .captureWindow)?.description ?? "(sin atajo)"

        Log.hotkeys.notice("🎹 registrando atajos globales")
        Log.hotkeys.notice("🎹  - toggleHistory: \(toggleStr, privacy: .public)")
        Log.hotkeys.notice("🎹  - captureSelection: \(selStr, privacy: .public)")
        Log.hotkeys.notice("🎹  - captureFullScreen: \(fullStr, privacy: .public)")
        Log.hotkeys.notice("🎹  - captureWindow: \(winStr, privacy: .public)")

        KeyboardShortcuts.onKeyDown(for: .toggleHistory) { [weak self] in
            Log.hotkeys.notice("🎹 → toggleHistory disparado")
            self?.onToggleHistory?()
        }
        KeyboardShortcuts.onKeyDown(for: .captureSelection) { [weak self] in
            Log.hotkeys.notice("🎹 → captureSelection disparado")
            self?.onCaptureSelection?()
        }
        KeyboardShortcuts.onKeyDown(for: .captureFullScreen) { [weak self] in
            Log.hotkeys.notice("🎹 → captureFullScreen disparado")
            self?.onCaptureFullScreen?()
        }
        KeyboardShortcuts.onKeyDown(for: .captureWindow) { [weak self] in
            Log.hotkeys.notice("🎹 → captureWindow disparado")
            self?.onCaptureWindow?()
        }
        KeyboardShortcuts.onKeyDown(for: .captureText) { [weak self] in
            Log.hotkeys.notice("🎹 → captureText disparado")
            self?.onCaptureText?()
        }
    }
}
