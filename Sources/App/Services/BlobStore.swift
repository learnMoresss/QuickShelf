import CryptoKit
import Foundation

final class BlobStore: @unchecked Sendable {
    let directory: URL

    init(baseDirectory: URL? = nil) throws {
        let root = baseDirectory ?? FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first!.appendingPathComponent("QuickShelf", isDirectory: true)
        directory = root.appendingPathComponent("Blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func store(_ data: Data, type: String) throws -> String {
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let ext = fileExtension(for: type)
        let filename = ext.isEmpty ? digest : "\(digest).\(ext)"
        let url = directory.appendingPathComponent(filename)
        if !FileManager.default.fileExists(atPath: url.path) {
            try data.write(to: url, options: .atomic)
        }
        return url.path
    }

    func data(at path: String) -> Data? { FileManager.default.contents(atPath: path) }

    func remove(paths: [String]) {
        for path in Set(paths) { try? FileManager.default.removeItem(atPath: path) }
    }

    private func fileExtension(for type: String) -> String {
        if type.contains("png") { return "png" }
        if type.contains("tiff") { return "tiff" }
        if type.contains("rtf") { return "rtf" }
        if type.contains("html") { return "html" }
        return "bin"
    }
}
