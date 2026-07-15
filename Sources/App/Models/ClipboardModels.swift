import AppKit
import Foundation
import GRDB

enum ClipboardKind: String, Codable, CaseIterable, Sendable {
    case text
    case richText
    case image
    case files

    var symbolName: String {
        switch self {
        case .text: "text.alignleft"
        case .richText: "textformat"
        case .image: "photo"
        case .files: "doc.on.doc"
        }
    }

    var label: String {
        switch self {
        case .text: "文本"
        case .richText: "富文本"
        case .image: "图片"
        case .files: "文件"
        }
    }
}

struct CapturedRepresentation: Sendable {
    let type: String
    let textValue: String?
    let data: Data?
    let ordinal: Int
}

struct CapturedClipboard: Sendable {
    let kind: ClipboardKind
    let preview: String
    let sourceAppBundleID: String?
    let sourceAppName: String?
    let contentHash: String
    let byteCount: Int64
    let representations: [CapturedRepresentation]
}

struct ClipboardItemRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Sendable {
    static let databaseTableName = "clipboardItem"

    var id: String
    var kind: String
    var preview: String
    var sourceAppBundleID: String?
    var sourceAppName: String?
    var createdAt: Double
    var lastCopiedAt: Double
    var copyCount: Int
    var isPinned: Bool
    var byteCount: Int64
    var contentHash: String

    var clipboardKind: ClipboardKind { ClipboardKind(rawValue: kind) ?? .text }
    var date: Date { Date(timeIntervalSince1970: lastCopiedAt) }
}

struct ClipboardRepresentationRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "clipboardRepresentation"

    var id: Int64?
    var itemID: String
    var type: String
    var storageKind: String
    var textValue: String?
    var filePath: String?
    var byteCount: Int64
    var ordinal: Int
}

struct StorageSummary: Sendable {
    let itemCount: Int
    let byteCount: Int64
}
