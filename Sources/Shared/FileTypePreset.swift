import Foundation

struct FileTypePreset: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    var displayName: String
    var fileExtension: String
    var baseName: String
    var isEnabled: Bool
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        displayName: String,
        fileExtension: String,
        baseName: String = "未命名",
        isEnabled: Bool = true,
        sortOrder: Int
    ) {
        self.id = id
        self.displayName = displayName
        self.fileExtension = Self.normalizedExtension(fileExtension)
        self.baseName = baseName
        self.isEnabled = isEnabled
        self.sortOrder = sortOrder
    }

    var isDotFile: Bool { baseName.isEmpty && !fileExtension.isEmpty }

    static func normalizedExtension(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
            .lowercased()
    }

    static func isValidExtension(_ value: String) -> Bool {
        let normalized = normalizedExtension(value)
        guard normalized.count <= 20 else { return false }
        if normalized.isEmpty { return true }
        return normalized.range(of: #"^[a-z0-9][a-z0-9._+-]*$"#, options: .regularExpression) != nil
    }

    static let defaults: [FileTypePreset] = {
        let values: [(String, String, String)] = [
            ("空白文件", "", "未命名"), ("文本文档", "txt", "未命名"),
            ("Markdown", "md", "未命名"), ("JSON", "json", "未命名"),
            ("YAML", "yml", "未命名"), ("XML", "xml", "未命名"),
            ("HTML", "html", "未命名"), ("CSS", "css", "未命名"),
            ("JavaScript", "js", "未命名"), ("TypeScript", "ts", "未命名"),
            ("Python", "py", "未命名"), ("Swift", "swift", "未命名"),
            ("Shell", "sh", "未命名"), ("CSV", "csv", "未命名"),
            ("环境变量", "env", ""), ("Git Ignore", "gitignore", "")
        ]
        return values.enumerated().map {
            FileTypePreset(displayName: $0.element.0, fileExtension: $0.element.1,
                           baseName: $0.element.2, sortOrder: $0.offset)
        }
    }()
}
