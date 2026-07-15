import XCTest
@testable import QuickShelf

final class AppDatabaseTests: XCTestCase {
    private func makeDatabase() throws -> (AppDatabase, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return (try AppDatabase(path: root.appendingPathComponent("test.sqlite").path,
                                blobDirectory: root), root)
    }

    private func capture(_ value: String, hash: String? = nil) -> CapturedClipboard {
        CapturedClipboard(
            kind: .text, preview: value, sourceAppBundleID: "tests", sourceAppName: "Tests",
            contentHash: hash ?? value, byteCount: Int64(value.utf8.count),
            representations: [.init(type: "public.utf8-plain-text", textValue: value,
                                    data: nil, ordinal: 0)]
        )
    }

    func testPersistenceAndDeduplication() throws {
        let (database, root) = try makeDatabase()
        defer { try? FileManager.default.removeItem(at: root) }
        let first = try database.upsert(capture("hello", hash: "same"))
        let second = try database.upsert(capture("hello", hash: "same"))
        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(try database.summary().itemCount, 1)
        XCTAssertEqual(second.copyCount, 2)
        XCTAssertEqual(try database.representations(for: second.id).first?.textValue, "hello")
    }

    func testPinAndClearUnpinned() throws {
        let (database, root) = try makeDatabase()
        defer { try? FileManager.default.removeItem(at: root) }
        let pinned = try database.upsert(capture("keep"))
        _ = try database.upsert(capture("remove"))
        try database.togglePin(id: pinned.id)
        try database.clearUnpinned()
        let items = try database.fetchItems()
        XCTAssertEqual(items.map(\.preview), ["keep"])
        XCTAssertTrue(items[0].isPinned)
    }

    func testHistoryIsPrunedToFiveHundredItems() throws {
        let (database, root) = try makeDatabase()
        defer { try? FileManager.default.removeItem(at: root) }
        for index in 0..<510 {
            _ = try database.upsert(capture("item-\(index)"))
        }
        let items = try database.fetchItems()
        XCTAssertEqual(items.count, AppDatabase.maxItems)
        XCTAssertEqual(items.first?.preview, "item-509")
        XCTAssertFalse(items.contains(where: { $0.preview == "item-0" }))
    }

    func testBinaryRepresentationRoundTrip() throws {
        let (database, root) = try makeDatabase()
        defer { try? FileManager.default.removeItem(at: root) }
        let data = Data([0, 1, 2, 3, 4])
        let capture = CapturedClipboard(
            kind: .image, preview: "图片", sourceAppBundleID: nil, sourceAppName: nil,
            contentHash: "binary", byteCount: Int64(data.count),
            representations: [.init(type: "public.png", textValue: nil, data: data, ordinal: 0)]
        )
        let item = try database.upsert(capture)
        let representation = try XCTUnwrap(database.representations(for: item.id).first)
        let path = try XCTUnwrap(representation.filePath)
        XCTAssertEqual(database.blobStore.data(at: path), data)
    }

    @MainActor
    func testHistorySelectionRewritesLatestSystemPasteboardItem() throws {
        let (database, root) = try makeDatabase()
        defer { try? FileManager.default.removeItem(at: root) }
        let item = try database.upsert(capture("QuickShelf-paste-test"))
        let representations = try database.representations(for: item.id)
        let pasteboard = NSPasteboard(
            name: NSPasteboard.Name("QuickShelfTests.\(UUID().uuidString)")
        )
        let originalChangeCount = pasteboard.changeCount

        let wrote = PasteService().rewritePasteboard(
            pasteboard,
            item: item,
            representations: representations,
            database: database,
            plainTextOnly: false
        )

        XCTAssertTrue(wrote)
        XCTAssertGreaterThan(pasteboard.changeCount, originalChangeCount)
        XCTAssertEqual(pasteboard.string(forType: .string), "QuickShelf-paste-test")
        XCTAssertEqual(pasteboard.string(forType: ClipboardMonitor.internalType), "")
    }
}
