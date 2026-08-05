import AppKit
import CoreGraphics
import Foundation
import Vision

/// Text recognition over images, on device.
///
/// Vision runs entirely locally — nothing about a screenshot leaves the Mac.
enum OCRService {
    /// Languages to try, best match first. The Mac's own language leads, with
    /// the other of the Spanish/English pair behind it: screenshots routinely
    /// mix both, and listing several costs nothing at recognition time.
    private static let languages: [Locale.Language] = {
        let system = Locale.preferredLanguages.first.map { Locale(identifier: $0).language }
        var ordered: [Locale.Language] = []
        if let system { ordered.append(system) }
        for fallback in ["es-ES", "en-US"] {
            let candidate = Locale(identifier: fallback).language
            if !ordered.contains(where: { $0.languageCode == candidate.languageCode }) {
                ordered.append(candidate)
            }
        }
        return ordered
    }()

    /// Recognised text, joined by lines. `nil` when the image holds no text —
    /// the common case for a screenshot of a photo or a UI with no copy.
    static func recognizeText(in image: CGImage) async -> String? {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = languages

        do {
            let observations = try await request.perform(on: image)
            let lines = observations.compactMap { $0.topCandidates(1).first?.string }
            let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return joined.isEmpty ? nil : joined
        } catch {
            Log.ocr.error("OCR falló: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    static func recognizeText(in image: NSImage) async -> String? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        return await recognizeText(in: cgImage)
    }

    static func recognizeText(atPath path: String) async -> String? {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }
        return await recognizeText(in: cgImage)
    }
}
