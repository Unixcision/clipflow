import AppKit

@MainActor
final class MenuBarController {
    private let statusItem: NSStatusItem
    private let onOpenHistory: () -> Void
    private let onPreferences: () -> Void
    private let onCapture: () -> Void
    private let onCaptureText: () -> Void
    private let onClearHistory: () -> Void

    init(onOpenHistory: @escaping () -> Void,
         onPreferences: @escaping () -> Void,
         onCapture: @escaping () -> Void,
         onCaptureText: @escaping () -> Void,
         onClearHistory: @escaping () -> Void) {
        self.onOpenHistory = onOpenHistory
        self.onPreferences = onPreferences
        self.onCapture = onCapture
        self.onCaptureText = onCaptureText
        self.onClearHistory = onClearHistory
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        configure()
    }

    private func configure() {
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "ClipFlow")
            button.image?.isTemplate = true
        }

        let menu = NSMenu()
        menu.addItem(makeMenuItem(title: L10n.menuOpenHistory, action: #selector(openHistoryAction), key: "v"))
        menu.addItem(makeMenuItem(title: L10n.menuScreenshot, action: #selector(captureAction), key: ""))
        menu.addItem(makeMenuItem(title: L10n.menuCaptureText, action: #selector(captureTextAction), key: ""))
        menu.addItem(.separator())
        menu.addItem(makeMenuItem(title: L10n.menuPreferences, action: #selector(preferencesAction), key: ","))
        menu.addItem(makeMenuItem(title: L10n.menuClearHistory, action: #selector(clearHistoryAction), key: ""))
        menu.addItem(.separator())
        menu.addItem(makeMenuItem(title: L10n.menuQuit, action: #selector(quitAction), key: "q"))

        for item in menu.items {
            item.target = self
        }

        statusItem.menu = menu
    }

    private func makeMenuItem(title: String, action: Selector, key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        return item
    }

    @objc private func openHistoryAction() { onOpenHistory() }
    @objc private func captureAction() { onCapture() }
    @objc private func captureTextAction() { onCaptureText() }
    @objc private func preferencesAction() { onPreferences() }
    @objc private func clearHistoryAction() { onClearHistory() }
    @objc private func quitAction() { NSApp.terminate(nil) }
}
