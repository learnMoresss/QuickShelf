import XCTest
@testable import QuickShelf

final class FileTypePresetTests: XCTestCase {
    func testDefaultPresetsAreUniqueAndOrdered() {
        let presets = FileTypePreset.defaults
        XCTAssertEqual(presets.count, 16)
        XCTAssertEqual(Set(presets.map(\.fileExtension)).count, presets.count)
        XCTAssertEqual(presets.map(\.sortOrder), Array(0..<presets.count))
        XCTAssertTrue(presets.allSatisfy { FileTypePreset.isValidExtension($0.fileExtension) })
    }

    func testSharedSettingsRoundTripWithIsolatedDefaults() {
        let suite = "QuickShelfTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SharedSettings(defaults: defaults)
        var presets = FileTypePreset.defaults
        presets[0].isEnabled = false
        settings.presets = Array(presets.reversed())
        XCTAssertEqual(settings.presets.first?.sortOrder, 0)
        XCTAssertEqual(settings.presets.last?.isEnabled, false)
        XCTAssertTrue(settings.isAvailable)
    }
}
