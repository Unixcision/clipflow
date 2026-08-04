import AppKit
import ApplicationServices
import SwiftUI

/// NSPanel subclass that can become key without stealing focus from the
/// underlying app (the Spotlight/Raycast pattern).
final class HistoryPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class HistoryWindowController: NSObject, NSWindowDelegate {
    private var panel: HistoryPanel?
    private let store: ClipboardStore
    private var globalEventMonitor: Any?
    /// Whoever was frontmost when the panel opened — the window the paste is
    /// meant to land in. Captured rather than assumed: relying on the panel
    /// never taking activation leaves the paste going nowhere if anything
    /// disturbs focus while the panel is up.
    private var previousApp: NSRunningApplication?

    init(store: ClipboardStore) {
        self.store = store
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    func toggle() {
        if isVisible { hide() } else { show() }
    }

    func show() {
        if panel == nil {
            panel = makePanel()
        }
        guard let panel else { return }

        // Remember the target before we put anything on screen.
        let front = NSWorkspace.shared.frontmostApplication
        if front?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = front
        }

        centerPanel(panel)
        installEventMonitors()
        // Show WITHOUT calling NSApp.activate — the nonactivatingPanel style
        // keeps the underlying app's key/focus state intact, so the eventual
        // CGEvent paste lands on the right window.
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    func hide() {
        removeEventMonitors()
        panel?.orderOut(nil)
    }

    private func makePanel() -> HistoryPanel {
        let p = HistoryPanel(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 540),
            // Borderless: the panel draws its own Tahoe-radius corners, so there
            // is no titlebar chrome to work around. Esc or a click outside closes it.
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isReleasedWhenClosed = false
        p.level = .floating
        p.hidesOnDeactivate = false
        // Transparent window so the rounded corners and the material behind the
        // content composite against the desktop instead of a grey rectangle.
        p.isOpaque = false
        p.backgroundColor = .clear
        // Always dark, whatever the system appearance is — the Spotlight and
        // Raycast approach. In light mode the HUD material renders as a milky
        // white slab that screams against a dark wallpaper or terminal; dark
        // sits on both without the jump.
        p.appearance = NSAppearance(named: .darkAqua)
        p.isMovableByWindowBackground = true
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.isFloatingPanel = true
        p.becomesKeyOnlyIfNeeded = false
        p.worksWhenModal = true
        p.delegate = self

        let view = HistoryView(
            store: store,
            onPick: { [weak self] item in self?.pickItem(item) },
            onClose: { [weak self] in self?.hide() }
        )
        p.contentView = NSHostingView(rootView: view)
        return p
    }

    private func centerPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let screenFrame = screen.visibleFrame
        let size = panel.frame.size
        let origin = NSPoint(
            x: screenFrame.midX - size.width / 2,
            y: screenFrame.midY - size.height / 2
        )
        panel.setFrameOrigin(origin)
    }

    // MARK: - Event monitors

    private func installEventMonitors() {
        removeEventMonitors()
        // Close when the user clicks outside the panel.
        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.hide() }
        }
    }

    private func removeEventMonitors() {
        if let monitor = globalEventMonitor {
            NSEvent.removeMonitor(monitor)
            globalEventMonitor = nil
        }
    }

    // MARK: - NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hide()
        return false
    }
    // NOTE: deliberately NOT implementing windowDidResignKey — that would
    // hide the panel when contextMenus open, breaking right-click actions.

    // MARK: - Pick & paste

    private func pickItem(_ item: ClipboardItem) {
        store.copyToPasteboard(item)
        let target = previousApp
        hide()

        // CGEvent.post is silently dropped without Accessibility permission —
        // the item lands on the clipboard and nothing else happens, which reads
        // as "ClipFlow stopped pasting" with no clue as to why. Say so instead.
        guard AXIsProcessTrusted() else {
            Log.app.error("⌘V sintético descartado: sin permiso de Accesibilidad")
            Self.promptForAccessibilityPermission()
            return
        }

        // The panel uses .nonactivatingPanel so the previous app should still be
        // key, but hand focus back explicitly rather than trusting that — a
        // paste that goes to the wrong window is worse than a slightly slower one.
        if let target, !target.isTerminated {
            target.activate()
        }

        // Let the panel finish hiding and the activation settle before ⌘V.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            Self.sendPasteShortcut()
        }
    }

    static func promptForAccessibilityPermission() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L10n.axTitle
        alert.informativeText = L10n.axBody
        alert.addButton(withTitle: L10n.openSettings)
        alert.addButton(withTitle: L10n.cancel)
        alert.alertStyle = .warning

        if alert.runModal() == .alertFirstButtonReturn {
            // This prompt is what registers the app in the Accessibility list.
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    static func sendPasteShortcut() {
        let source = CGEventSource(stateID: .combinedSessionState)
        source?.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )

        let vKey: CGKeyCode = 0x09 // 'v'
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cgSessionEventTap)
        keyUp?.post(tap: .cgSessionEventTap)
    }
}
