import AppKit
import Combine
import Foundation
import GRDB

@MainActor
final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []

    private let dbQueue: DatabaseQueue
    private let blobsDirectory: URL
    private let maxItems: Int
    private let retentionDays: Int

    init(maxItems: Int = 100, retentionDays: Int = 365) throws {
        self.maxItems = maxItems
        self.retentionDays = retentionDays

        let fm = FileManager.default
        let appSupport = try fm.url(for: .applicationSupportDirectory,
                                    in: .userDomainMask,
                                    appropriateFor: nil,
                                    create: true)
        let clipflowDir = appSupport.appendingPathComponent("ClipFlow", isDirectory: true)
        let blobsDir = clipflowDir.appendingPathComponent("blobs", isDirectory: true)
        try fm.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        self.blobsDirectory = blobsDir

        let dbPath = clipflowDir.appendingPathComponent("clipboard.sqlite").path
        var config = Configuration()
        config.label = "ClipFlowDB"
        self.dbQueue = try DatabaseQueue(path: dbPath, configuration: config)

        try migrate()
        try refresh()
    }

    private func migrate() throws {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "clipboard_items") { t in
                t.column("id", .text).primaryKey()
                t.column("kind", .text).notNull()
                t.column("content", .text).notNull()
                t.column("preview_path", .text)
                t.column("source_app", .text)
                t.column("created_at", .datetime).notNull()
                t.column("pinned", .boolean).notNull().defaults(to: false)
                t.column("content_hash", .text).notNull()
            }
            try db.create(index: "idx_created", on: "clipboard_items", columns: ["created_at"])
            try db.create(index: "idx_hash", on: "clipboard_items", columns: ["content_hash"])
        }
        try migrator.migrate(dbQueue)
    }

    func ingest(_ capture: RawClipboardCapture) throws {
        let hash = capture.contentHash()

        // Dedupe: if last item has same hash, just bump its timestamp
        if let existing = try dbQueue.read({ db in
            try ClipboardItem.filter(ClipboardItem.Columns.contentHash == hash).fetchOne(db)
        }) {
            try dbQueue.write { db in
                var updated = existing
                updated.createdAt = Date()
                try updated.update(db)
            }
            try refresh()
            return
        }

        let id = UUID().uuidString
        var content = ""
        var previewPath: String? = nil

        switch capture.payload {
        case .text(let str):
            content = str
        case .image(let img):
            let url = blobsDirectory.appendingPathComponent("\(id).png")
            if let png = img.pngData() {
                try png.write(to: url, options: .atomic)
                content = url.path
                previewPath = url.path
            } else {
                return
            }
        case .files(let urls):
            content = urls.map(\.path).joined(separator: "\n")
        }

        let item = ClipboardItem(
            id: id,
            kind: capture.kind,
            content: content,
            previewPath: previewPath,
            sourceApp: capture.sourceApp,
            createdAt: Date(),
            pinned: false,
            contentHash: hash
        )

        try dbQueue.write { db in
            try item.insert(db)
        }

        try enforceRetention()
        try refresh()
    }

    func togglePin(_ item: ClipboardItem) throws {
        try dbQueue.write { db in
            var updated = item
            updated.pinned.toggle()
            try updated.update(db)
        }
        try refresh()
    }

    func delete(_ item: ClipboardItem) throws {
        if let preview = item.previewPath {
            try? FileManager.default.removeItem(atPath: preview)
        }
        _ = try dbQueue.write { db in
            try ClipboardItem.filter(ClipboardItem.Columns.id == item.id).deleteAll(db)
        }
        try refresh()
    }

    func clearAll(keepingPinned: Bool = true) throws {
        let toDelete: [ClipboardItem] = try dbQueue.read { db in
            if keepingPinned {
                return try ClipboardItem.filter(ClipboardItem.Columns.pinned == false).fetchAll(db)
            }
            return try ClipboardItem.fetchAll(db)
        }
        for item in toDelete {
            if let preview = item.previewPath {
                try? FileManager.default.removeItem(atPath: preview)
            }
        }
        _ = try dbQueue.write { db in
            if keepingPinned {
                try ClipboardItem.filter(ClipboardItem.Columns.pinned == false).deleteAll(db)
            } else {
                try ClipboardItem.deleteAll(db)
            }
        }
        try refresh()
    }

    private func enforceRetention() throws {
        let cutoff = Date().addingTimeInterval(-Double(retentionDays) * 86_400)
        let expired: [ClipboardItem] = try dbQueue.read { db in
            try ClipboardItem
                .filter(ClipboardItem.Columns.pinned == false)
                .filter(ClipboardItem.Columns.createdAt < cutoff)
                .fetchAll(db)
        }
        for item in expired {
            if let preview = item.previewPath {
                try? FileManager.default.removeItem(atPath: preview)
            }
        }
        _ = try dbQueue.write { db in
            try ClipboardItem
                .filter(ClipboardItem.Columns.pinned == false)
                .filter(ClipboardItem.Columns.createdAt < cutoff)
                .deleteAll(db)
        }

        // Trim by count (keep pinned + most recent unpinned)
        let unpinnedCount: Int = try dbQueue.read { db in
            try ClipboardItem.filter(ClipboardItem.Columns.pinned == false).fetchCount(db)
        }
        if unpinnedCount > maxItems {
            let toDelete: [ClipboardItem] = try dbQueue.read { db in
                try ClipboardItem
                    .filter(ClipboardItem.Columns.pinned == false)
                    .order(ClipboardItem.Columns.createdAt.asc)
                    .limit(unpinnedCount - maxItems)
                    .fetchAll(db)
            }
            for item in toDelete {
                if let preview = item.previewPath {
                    try? FileManager.default.removeItem(atPath: preview)
                }
            }
            let ids = toDelete.map(\.id)
            _ = try dbQueue.write { db in
                try ClipboardItem.filter(ids.contains(ClipboardItem.Columns.id)).deleteAll(db)
            }
        }
    }

    private func refresh() throws {
        let fetched: [ClipboardItem] = try dbQueue.read { db in
            try ClipboardItem
                .order(
                    ClipboardItem.Columns.pinned.desc,
                    ClipboardItem.Columns.createdAt.desc
                )
                .fetchAll(db)
        }
        self.items = fetched
    }

    // MARK: - Copy back to pasteboard

    func copyToPasteboard(_ item: ClipboardItem) {
        let pb = NSPasteboard.general
        pb.clearContents()

        switch item.kind {
        case .text, .link, .color:
            pb.setString(item.content, forType: .string)
        case .image:
            if let path = item.previewPath, let img = NSImage(contentsOfFile: path) {
                pb.writeObjects([img])
            }
        case .file:
            let urls = item.content.split(separator: "\n").compactMap { URL(fileURLWithPath: String($0)) }
            pb.writeObjects(urls as [NSURL])
        }
    }
}

extension NSImage {
    func pngData() -> Data? {
        guard let tiff = tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
