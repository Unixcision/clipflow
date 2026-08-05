import Foundation
import GRDB

enum ClipboardItemKind: String, Codable, CaseIterable {
    case text
    case image
    case file
    case link
    case color
}

struct ClipboardItem: Codable, Identifiable, Equatable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "clipboard_items"

    var id: String
    var kind: ClipboardItemKind
    var content: String
    var previewPath: String?
    var sourceApp: String?
    var createdAt: Date
    var pinned: Bool
    var contentHash: String
    /// Text recognised in the image, filled in asynchronously after the item is
    /// stored. Always nil for non-image kinds.
    var ocrText: String?

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case content
        case previewPath = "preview_path"
        case sourceApp = "source_app"
        case createdAt = "created_at"
        case pinned
        case contentHash = "content_hash"
        case ocrText = "ocr_text"
    }

    enum Columns {
        static let id = Column(CodingKeys.id)
        static let kind = Column(CodingKeys.kind)
        static let content = Column(CodingKeys.content)
        static let previewPath = Column(CodingKeys.previewPath)
        static let sourceApp = Column(CodingKeys.sourceApp)
        static let createdAt = Column(CodingKeys.createdAt)
        static let pinned = Column(CodingKeys.pinned)
        static let contentHash = Column(CodingKeys.contentHash)
        static let ocrText = Column(CodingKeys.ocrText)
    }

    /// Whether this item carries recognised text worth offering to the user.
    var hasRecognizedText: Bool {
        guard let ocrText else { return false }
        return !ocrText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var displayTitle: String {
        switch kind {
        case .text, .link, .color:
            let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? L10n.emptyItem : String(trimmed.prefix(120))
        case .image:
            if let url = URL(string: content) {
                return url.lastPathComponent
            }
            return L10n.kindImage
        case .file:
            return (content as NSString).lastPathComponent
        }
    }

    var isScreenshot: Bool {
        guard kind == .image, let path = previewPath else { return false }
        return path.contains("screenshot") || sourceApp == "screencapture"
    }
}
