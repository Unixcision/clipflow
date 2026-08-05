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

    // MARK: - Capture to text

    /// Select a region, run OCR on it and leave the recognised text on the
    /// clipboard — no image involved.
    func captureText(completion: @escaping (Result<String, Error>) -> Void) {
        Log.screenshot.notice("🔎 captureText iniciado")

        // Only the change count crosses into the handler — NSPasteboard is not
        // Sendable, so the singleton is fetched again on the main queue.
        let changeCountBefore = NSPasteboard.general.changeCount

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        // Same flags as an interactive capture: the image lands on the
        // clipboard and we replace it with its text.
        process.arguments = ["-i", "-c"]

        process.terminationHandler = { proc in
            let exitCode = proc.terminationStatus

            DispatchQueue.main.async {
                let pasteboard = NSPasteboard.general
                guard pasteboard.changeCount != changeCountBefore,
                      let image = NSImage(pasteboard: pasteboard) else {
                    if exitCode != 0 {
                        completion(.failure(ScreenshotError.permissionDenied))
                    } else {
                        completion(.failure(ScreenshotError.cancelled))
                    }
                    return
                }

                Task {
                    guard let text = await OCRService.recognizeText(in: image) else {
                        Log.screenshot.notice("🔎 sin texto reconocible en la selección")
                        await MainActor.run { completion(.failure(ScreenshotError.noTextFound)) }
                        return
                    }
                    await MainActor.run {
                        // Swap the image out for its text.
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.setString(text, forType: .string)
                        Log.screenshot.notice("🔎 texto copiado: \(text.count) caracteres")
                        self.showTextNotification(characters: text.count)
                        completion(.success(text))
                    }
                }
            }
        }

        do {
            try process.run()
        } catch {
            Log.screenshot.error("❌ error lanzando screencapture: \(error.localizedDescription, privacy: .public)")
            completion(.failure(error))
        }
    }

    private func showTextNotification(characters: Int) {
        let content = UNMutableNotificationContent()
        content.title = L10n.ocrNotificationTitle
        content.body = L10n.ocrNotificationBody(characters)
        content.sound = nil
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        ) { _ in }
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
    case noTextFound
    var errorDescription: String? {
        switch self {
        case .cancelled: return "Screenshot cancelled"
        case .permissionDenied: return "Screen Recording permission denied"
        case .encodingFailed: return "Could not encode image"
        case .noTextFound: return "No text found in the selection"
        }
    }
}
