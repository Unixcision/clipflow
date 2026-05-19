import AppKit
import CoreGraphics
import Foundation
import UserNotifications

enum ScreenshotMode: String {
    case selection
    case fullScreen
    case window

    /// Arguments for `screencapture`. `-c` goes straight to the clipboard,
    /// which avoids the macOS Tahoe bug "could not create image from rect"
    /// that hits when writing to a temp PNG from an ad-hoc signed app.
    var screencaptureArgs: [String] {
        switch self {
        case .selection: return ["-i", "-c"]
        case .fullScreen: return ["-c"]
        case .window: return ["-i", "-W", "-c"]
        }
    }

    var label: String {
        switch self {
        case .selection: return "selection"
        case .fullScreen: return "full screen"
        case .window: return "window"
        }
    }
}

final class ScreenshotService {
    private let destinationDirectory: URL

    init(destinationDirectory: URL? = nil) {
        if let dest = destinationDirectory {
            self.destinationDirectory = dest
        } else {
            let fm = FileManager.default
            let desktop = fm.urls(for: .desktopDirectory, in: .userDomainMask).first
                ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
            let screenshots = desktop.appendingPathComponent("Screenshots", isDirectory: true)
            try? fm.createDirectory(at: screenshots, withIntermediateDirectories: true)
            self.destinationDirectory = screenshots
        }
    }

    func capture(mode: ScreenshotMode, completion: @escaping (Result<URL, Error>) -> Void) {
        Log.screenshot.notice("📸 capture(\(mode.rawValue, privacy: .public)) iniciado")

        // Snapshot pasteboard changeCount: lets us detect whether screencapture
        // actually produced an image (vs the user cancelling the selection).
        let changeCountBefore = NSPasteboard.general.changeCount

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = mode.screencaptureArgs

        Log.screenshot.notice("📸 ejecutando /usr/sbin/screencapture \(process.arguments?.joined(separator: " ") ?? "", privacy: .public)")

        // IMPORTANT: do NOT attach Pipes here. With Pipes on stderr/stdout,
        // `screencapture -i` reports "could not create image from rect" on
        // macOS Tahoe. Letting it inherit the parent's fds fixes the bug.
        // We lose stderr capture but the pasteboard tells us if it worked.

        process.terminationHandler = { proc in
            let exitCode = proc.terminationStatus
            Log.screenshot.notice("📸 screencapture exit=\(exitCode)")

            DispatchQueue.main.async {
                let pb = NSPasteboard.general
                let pasteboardChanged = pb.changeCount != changeCountBefore

                guard pasteboardChanged, let image = NSImage(pasteboard: pb) else {
                    if exitCode != 0 {
                        // Non-zero exit + no image: likely permission missing
                        // (Tahoe doesn't always print a clear stderr message).
                        Log.screenshot.error("📸 exit=\(exitCode) sin imagen — posible falta de permisos")
                        completion(.failure(ScreenshotError.permissionDenied))
                    } else {
                        Log.screenshot.notice("📸 cancelado por el usuario")
                        completion(.failure(ScreenshotError.cancelled))
                    }
                    return
                }

                // Image is already on clipboard. Save a copy to Desktop too.
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US")
                formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
                let filename = "Screenshot \(formatter.string(from: Date())).png"
                let finalURL = self.destinationDirectory.appendingPathComponent(filename)

                if let png = image.pngData() {
                    do {
                        try png.write(to: finalURL, options: .atomic)
                        Log.screenshot.notice("📸 archivo guardado en \(finalURL.path, privacy: .public)")
                    } catch {
                        Log.screenshot.error("⚠️ no pude guardar archivo: \(error.localizedDescription, privacy: .public) (imagen sigue en portapapeles)")
                    }
                } else {
                    Log.screenshot.error("⚠️ no pude convertir imagen a PNG (imagen sigue en portapapeles)")
                }

                self.showSuccessNotification(mode: mode, url: finalURL)
                completion(.success(finalURL))
            }
        }

        do {
            try process.run()
        } catch {
            Log.screenshot.error("❌ error lanzando screencapture: \(error.localizedDescription, privacy: .public)")
            completion(.failure(error))
        }
    }

    private func showSuccessNotification(mode: ScreenshotMode, url: URL) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Screenshot (\(mode.label))"
        content.body = "Saved to \(url.lastPathComponent) and copied to clipboard"
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        center.add(request) { _ in }
    }

    // MARK: - Permission helpers

    static func hasScreenRecordingPermission() -> Bool {
        return CGPreflightScreenCaptureAccess()
    }

    static func requestScreenRecordingPermission() {
        _ = CGRequestScreenCaptureAccess()
    }
}

enum ScreenshotError: LocalizedError {
    case cancelled
    case permissionDenied
    case encodingFailed
    var errorDescription: String? {
        switch self {
        case .cancelled: return "Screenshot cancelled"
        case .permissionDenied: return "Screen Recording permission denied"
        case .encodingFailed: return "Could not encode image"
        }
    }
}
