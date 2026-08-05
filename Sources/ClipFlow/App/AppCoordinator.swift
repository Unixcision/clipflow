import AppKit
import Combine
import UserNotifications

@MainActor
final class AppCoordinator {
    private let monitor: ClipboardMonitor
    private let store: ClipboardStore
    private let hotkeys: HotkeyManager
    private let screenshot: ScreenshotService
    private let historyWindow: HistoryWindowController
    private let preferencesWindow = PreferencesWindowController()
    private var menubar: MenuBarController?
    private var cancellables = Set<AnyCancellable>()

    init() throws {
        self.store = try ClipboardStore()
        self.monitor = ClipboardMonitor()
        self.hotkeys = HotkeyManager()
        self.screenshot = ScreenshotService()
        self.historyWindow = HistoryWindowController(store: store)
    }

    func start() {
        Log.app.notice("🚀 arrancando AppCoordinator")

        // Notification permission (silent failure if denied)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        // Wire monitor -> store
        monitor.itemPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] capture in
                do {
                    try self?.store.ingest(capture)
                    Log.clipboard.notice("📋 ingest OK: kind=\(capture.kind.rawValue) from=\(capture.sourceApp ?? "?")")
                } catch {
                    Log.clipboard.error("error ingesting: \(error.localizedDescription)")
                }
            }
            .store(in: &cancellables)

        monitor.start()
        Log.clipboard.notice("📋 ClipboardMonitor arrancado")

        // Catch up on images captured before OCR existed, so search covers the
        // whole history from the first launch after updating.
        store.backfillMissingOCR()

        // Wire hotkeys
        hotkeys.onToggleHistory = { [weak self] in
            self?.historyWindow.toggle()
        }
        hotkeys.onCaptureSelection = { [weak self] in
            self?.takeScreenshot(.selection)
        }
        hotkeys.onCaptureFullScreen = { [weak self] in
            self?.takeScreenshot(.fullScreen)
        }
        hotkeys.onCaptureWindow = { [weak self] in
            self?.takeScreenshot(.window)
        }
        hotkeys.onCaptureText = { [weak self] in
            self?.captureTextFromScreen()
        }
        hotkeys.register()

        // Menubar
        self.menubar = MenuBarController(
            onOpenHistory: { [weak self] in self?.historyWindow.toggle() },
            onPreferences: { [weak self] in self?.preferencesWindow.show() },
            onCapture: { [weak self] in self?.takeScreenshot(.selection) },
            onCaptureText: { [weak self] in self?.captureTextFromScreen() },
            onClearHistory: { [weak self] in
                try? self?.store.clearAll(keepingPinned: true)
            }
        )

        // Trigger native macOS prompt for Screen Recording on first launch.
        // ONLY way to get a working TCC entry (auth_value=2). UPDATE on TCC.db
        // is blocked by SIP/AMFI even with sudo. The dialog is async/non-blocking.
        if !ScreenshotService.hasScreenRecordingPermission() {
            Log.screenshot.warning("⚠️ sin permiso de Grabación de Pantalla — disparando prompt nativo")
            ScreenshotService.requestScreenRecordingPermission()
        } else {
            Log.screenshot.notice("✅ permiso de Grabación de Pantalla concedido")
        }

        // Same story for Accessibility, which is what lets us inject ⌘V. Without
        // it the paste silently does nothing, so ask up front instead of waiting
        // for the user to wonder why clicking an item stopped working.
        if AXIsProcessTrusted() {
            Log.app.notice("✅ permiso de Accesibilidad concedido")
        } else {
            Log.app.warning("⚠️ sin permiso de Accesibilidad — el pegado automático no funcionará")
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
    }

    private func takeScreenshot(_ mode: ScreenshotMode) {
        let preflight = ScreenshotService.hasScreenRecordingPermission()
        Log.screenshot.notice("📸 takeScreenshot mode=\(mode.rawValue, privacy: .public) preflight=\(preflight)")

        // Don't trust preflight on ad-hoc signed apps — just run screencapture and see what happens.
        screenshot.capture(mode: mode) { [weak self] result in
            switch result {
            case .success(let url):
                Log.screenshot.notice("✅ captura OK -> \(url.path, privacy: .public)")
            case .failure(let error):
                if case ScreenshotError.cancelled = error {
                    Log.screenshot.notice("captura cancelada por el usuario")
                } else if case ScreenshotError.permissionDenied = error {
                    Log.screenshot.error("❌ permiso denegado")
                    self?.promptForScreenRecordingPermission()
                } else {
                    Log.screenshot.error("❌ captura falló: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    private func captureTextFromScreen() {
        Log.ocr.notice("🔎 captura de texto solicitada")
        screenshot.captureText { result in
            switch result {
            case .success(let text):
                Log.ocr.notice("✅ texto copiado (\(text.count) caracteres)")
            case .failure(let error):
                switch error {
                case ScreenshotError.cancelled:
                    Log.ocr.notice("captura de texto cancelada")
                case ScreenshotError.noTextFound:
                    Log.ocr.notice("no se reconoció texto en la selección")
                case ScreenshotError.permissionDenied:
                    self.promptForScreenRecordingPermission()
                default:
                    Log.ocr.error("❌ captura de texto falló: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    private func promptForScreenRecordingPermission() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "ClipFlow needs Screen Recording permission"
        alert.informativeText = """
To take screenshots, ClipFlow needs access to Screen Recording in System Settings.

1. Click "Open Settings"
2. Enable the "ClipFlow" toggle in the list
3. Restart ClipFlow (menubar icon → Quit → relaunch)
"""
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .informational

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            // Trigger the system request so ClipFlow appears in the list
            ScreenshotService.requestScreenRecordingPermission()
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
