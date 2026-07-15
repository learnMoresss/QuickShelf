import AppKit
import XCTest
@testable import QuickShelf

final class BrandAssetTests: XCTestCase {
    @MainActor
    func testStatusBarLogoIsValidTemplateImage() throws {
        let image = StatusBarLogo.image

        XCTAssertTrue(image.isTemplate)
        XCTAssertEqual(image.size.width, 18, accuracy: 0.001)
        XCTAssertEqual(image.size.height, 18, accuracy: 0.001)

        let tiff = try XCTUnwrap(image.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: tiff))
        XCTAssertGreaterThan(bitmap.pixelsWide, 0)
        XCTAssertGreaterThan(bitmap.pixelsHigh, 0)
        XCTAssertTrue(bitmap.hasAlpha)
    }

    @MainActor
    func testHistoryPanelDoesNotActivateQuickShelf() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let database = try AppDatabase(
            path: root.appendingPathComponent("history.sqlite").path,
            blobDirectory: root
        )
        let controller = HistoryPanelController(model: AppModel(database: database))

        XCTAssertTrue(controller.usesNonactivatingPanel)
    }

    func testFinderExtensionHasRequiredSandboxEntitlements() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = projectRoot.appendingPathComponent("Config/FinderExtension.entitlements")
        let data = try Data(contentsOf: url)
        let values = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )

        XCTAssertEqual(values["com.apple.security.app-sandbox"] as? Bool, true)
        XCTAssertEqual(values["com.apple.security.files.user-selected.read-write"] as? Bool, true)
        let paths = try XCTUnwrap(
            values["com.apple.security.temporary-exception.files.absolute-path.read-write"]
                as? [String]
        )
        XCTAssertTrue(paths.contains("/Users/"))
        XCTAssertTrue(paths.contains("/Volumes/"))
    }

    @MainActor
    func testPasteEventUsesMaccyCompatibleModifierFlags() {
        let rawValue = PasteService.pasteEventFlags.rawValue
        XCTAssertNotEqual(rawValue & CGEventFlags.maskCommand.rawValue, 0)
        XCTAssertNotEqual(rawValue & 0x000008, 0)
    }

    func testAccessibilityChecksTheActualEventPostingCapability() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(contentsOf: projectRoot.appendingPathComponent(
            "Sources/App/Services/AccessibilityPermission.swift"
        ))
        XCTAssertTrue(source.contains("CGPreflightPostEventAccess()"))
        XCTAssertTrue(source.contains("CGRequestPostEventAccess()"))
    }
}
