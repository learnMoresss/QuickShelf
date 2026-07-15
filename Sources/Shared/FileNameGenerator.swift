import Foundation

enum FileNameGenerator {
    static func candidateName(for preset: FileTypePreset, index: Int) -> String {
        precondition(index >= 1)
        let suffix = index == 1 ? "" : (preset.isDotFile ? ".\(index)" : " \(index)")
        if preset.isDotFile { return ".\(preset.fileExtension)\(suffix)" }
        let stem = preset.baseName.isEmpty ? "未命名" : preset.baseName
        let ext = preset.fileExtension.isEmpty ? "" : ".\(preset.fileExtension)"
        return "\(stem)\(suffix)\(ext)"
    }

    static func uniqueURL(in directory: URL, preset: FileTypePreset,
                          fileManager: FileManager = .default) -> URL {
        for index in 1...10_000 {
            let url = directory.appendingPathComponent(candidateName(for: preset, index: index))
            if !fileManager.fileExists(atPath: url.path) { return url }
        }
        return directory.appendingPathComponent("未命名-\(UUID().uuidString).\(preset.fileExtension)")
    }
}
