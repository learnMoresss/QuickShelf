import XCTest
@testable import QuickShelf

final class FileNameGeneratorTests: XCTestCase {
    func testRegularNamesAndCollisions() throws {
        let preset = FileTypePreset(displayName: "文本", fileExtension: "txt", sortOrder: 0)
        XCTAssertEqual(FileNameGenerator.candidateName(for: preset, index: 1), "未命名.txt")
        XCTAssertEqual(FileNameGenerator.candidateName(for: preset, index: 2), "未命名 2.txt")

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data().write(to: directory.appendingPathComponent("未命名.txt"))
        XCTAssertEqual(FileNameGenerator.uniqueURL(in: directory, preset: preset).lastPathComponent,
                       "未命名 2.txt")
    }

    func testDotFileNames() {
        let preset = FileTypePreset(displayName: "环境变量", fileExtension: ".env",
                                    baseName: "", sortOrder: 0)
        XCTAssertEqual(FileNameGenerator.candidateName(for: preset, index: 1), ".env")
        XCTAssertEqual(FileNameGenerator.candidateName(for: preset, index: 2), ".env.2")
    }

    func testExtensionValidation() {
        XCTAssertTrue(FileTypePreset.isValidExtension("toml"))
        XCTAssertTrue(FileTypePreset.isValidExtension("d.ts"))
        XCTAssertFalse(FileTypePreset.isValidExtension("../bad"))
        XCTAssertFalse(FileTypePreset.isValidExtension("a/b"))
    }
}
