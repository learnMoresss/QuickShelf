import Foundation
import GRDB

final class AppDatabase: @unchecked Sendable {
    static let maxItems = 500
    static let maxBytes: Int64 = 250 * 1024 * 1024

    private let queue: DatabaseQueue
    let blobStore: BlobStore

    init(path: String? = nil, blobDirectory: URL? = nil) throws {
        blobStore = try BlobStore(baseDirectory: blobDirectory)
        if let path {
            queue = try DatabaseQueue(path: path)
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                   in: .userDomainMask).first!
                .appendingPathComponent("QuickShelf", isDirectory: true)
            try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            queue = try DatabaseQueue(path: support.appendingPathComponent("history.sqlite").path)
        }
        try migrate()
    }

    private func migrate() throws {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "clipboardItem") { table in
                table.column("id", .text).primaryKey()
                table.column("kind", .text).notNull()
                table.column("preview", .text).notNull()
                table.column("sourceAppBundleID", .text)
                table.column("sourceAppName", .text)
                table.column("createdAt", .double).notNull()
                table.column("lastCopiedAt", .double).notNull().indexed()
                table.column("copyCount", .integer).notNull().defaults(to: 1)
                table.column("isPinned", .boolean).notNull().defaults(to: false).indexed()
                table.column("byteCount", .integer).notNull()
                table.column("contentHash", .text).notNull().unique()
            }
            try db.create(table: "clipboardRepresentation") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("itemID", .text).notNull()
                    .references("clipboardItem", onDelete: .cascade)
                table.column("type", .text).notNull()
                table.column("storageKind", .text).notNull()
                table.column("textValue", .text)
                table.column("filePath", .text)
                table.column("byteCount", .integer).notNull()
                table.column("ordinal", .integer).notNull()
            }
        }
        try migrator.migrate(queue)
    }

    @discardableResult
    func upsert(_ capture: CapturedClipboard) throws -> ClipboardItemRecord {
        let now = Date().timeIntervalSince1970
        var item = try queue.write { db -> ClipboardItemRecord in
            let existing = try ClipboardItemRecord
                .filter(Column("contentHash") == capture.contentHash).fetchOne(db)
            let id = existing?.id ?? UUID().uuidString
            if existing != nil {
                try ClipboardRepresentationRecord.filter(Column("itemID") == id).deleteAll(db)
            }
            let row = ClipboardItemRecord(
                id: id,
                kind: capture.kind.rawValue,
                preview: capture.preview,
                sourceAppBundleID: capture.sourceAppBundleID,
                sourceAppName: capture.sourceAppName,
                createdAt: existing?.createdAt ?? now,
                lastCopiedAt: now,
                copyCount: (existing?.copyCount ?? 0) + 1,
                isPinned: existing?.isPinned ?? false,
                byteCount: capture.byteCount,
                contentHash: capture.contentHash
            )
            try row.save(db)
            for representation in capture.representations {
                let path: String?
                if let data = representation.data {
                    path = try blobStore.store(data, type: representation.type)
                } else { path = nil }
                let rep = ClipboardRepresentationRecord(
                    id: nil, itemID: id, type: representation.type,
                    storageKind: path == nil ? "inline" : "file",
                    textValue: representation.textValue, filePath: path,
                    byteCount: Int64(representation.data?.count
                                     ?? representation.textValue?.utf8.count ?? 0),
                    ordinal: representation.ordinal
                )
                try rep.insert(db)
            }
            return row
        }
        try enforceLimits()
        item = try fetchItem(id: item.id) ?? item
        return item
    }

    func fetchItems(search: String = "") throws -> [ClipboardItemRecord] {
        try queue.read { db in
            var request = ClipboardItemRecord.order(
                Column("isPinned").desc, Column("lastCopiedAt").desc
            )
            if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                request = request.filter(Column("preview").like("%\(search)%"))
            }
            return try request.fetchAll(db)
        }
    }

    func fetchItem(id: String) throws -> ClipboardItemRecord? {
        try queue.read { db in try ClipboardItemRecord.fetchOne(db, key: id) }
    }

    func representations(for itemID: String) throws -> [ClipboardRepresentationRecord] {
        try queue.read { db in
            try ClipboardRepresentationRecord.filter(Column("itemID") == itemID)
                .order(Column("ordinal")).fetchAll(db)
        }
    }

    func togglePin(id: String) throws {
        try queue.write { db in
            guard var item = try ClipboardItemRecord.fetchOne(db, key: id) else { return }
            item.isPinned.toggle()
            try item.update(db)
        }
    }

    func delete(id: String) throws {
        let paths = try queue.write { db -> [String] in
            let paths = try String.fetchAll(db, sql:
                "SELECT filePath FROM clipboardRepresentation WHERE itemID = ? AND filePath IS NOT NULL",
                arguments: [id])
            _ = try ClipboardItemRecord.deleteOne(db, key: id)
            return paths
        }
        blobStore.remove(paths: paths)
    }

    func clearUnpinned() throws { try clear(wherePinned: false) }
    func clearAll() throws { try clear(wherePinned: nil) }

    private func clear(wherePinned pinned: Bool?) throws {
        let paths = try queue.write { db -> [String] in
            let condition = pinned.map { $0 ? "i.isPinned = 1" : "i.isPinned = 0" }
            let whereClause = condition.map { "WHERE \($0) AND r.filePath IS NOT NULL" }
                ?? "WHERE r.filePath IS NOT NULL"
            let paths = try String.fetchAll(db, sql: """
                SELECT r.filePath FROM clipboardRepresentation r
                JOIN clipboardItem i ON i.id = r.itemID
                \(whereClause)
                """)
            if let pinned {
                try db.execute(sql: "DELETE FROM clipboardItem WHERE isPinned = ?", arguments: [pinned])
            } else {
                try db.execute(sql: "DELETE FROM clipboardItem")
            }
            return paths
        }
        blobStore.remove(paths: paths)
    }

    func summary() throws -> StorageSummary {
        try queue.read { db in
            let count = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clipboardItem") ?? 0
            let bytes = try Int64.fetchOne(db, sql: "SELECT COALESCE(SUM(byteCount), 0) FROM clipboardItem") ?? 0
            return StorageSummary(itemCount: count, byteCount: bytes)
        }
    }

    private func enforceLimits() throws {
        var removedPaths: [String] = []
        try queue.write { db in
            var count = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clipboardItem") ?? 0
            var bytes = try Int64.fetchOne(db, sql: "SELECT COALESCE(SUM(byteCount), 0) FROM clipboardItem") ?? 0
            let candidates = try ClipboardItemRecord.filter(Column("isPinned") == false)
                .order(Column("lastCopiedAt").asc).fetchAll(db)
            for candidate in candidates where count > Self.maxItems || bytes > Self.maxBytes {
                removedPaths += try String.fetchAll(db, sql:
                    "SELECT filePath FROM clipboardRepresentation WHERE itemID = ? AND filePath IS NOT NULL",
                    arguments: [candidate.id])
                _ = try ClipboardItemRecord.deleteOne(db, key: candidate.id)
                count -= 1
                bytes -= candidate.byteCount
            }
        }
        blobStore.remove(paths: removedPaths)
    }
}
