import Cocoa
import FinderSync
import os

private let logger = Logger(subsystem: "com.blacktom.QuickShelf", category: "FinderExtension")

final class FinderSync: FIFinderSync {
    private var menuSnapshot: [FileTypePreset] = []

    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
        logger.info("QuickShelf Finder extension started")
    }

    override var toolbarItemName: String { "QuickShelf 新建文件" }
    override var toolbarItemToolTip: String { "在当前文件夹中新建空白文件" }
    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: "新建文件") ?? NSImage()
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let controller = FIFinderSyncController.default()
        switch menuKind {
        case .contextualMenuForItems:
            guard let selected = controller.selectedItemURLs(), selected.count == 1,
                  isDirectory(selected[0]) else { return nil }
        case .contextualMenuForContainer, .toolbarItemMenu:
            guard controller.targetedURL() != nil else { return nil }
        default:
            return nil
        }
        return buildMenu()
    }

    private func buildMenu() -> NSMenu {
        menuSnapshot = SharedSettings.shared.presets.filter(\.isEnabled)
        let root = NSMenu(title: "")
        let parent = NSMenuItem(title: "新建文件", action: nil, keyEquivalent: "")
        parent.image = NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: nil)
        let submenu = NSMenu(title: "新建文件")

        if menuSnapshot.isEmpty {
            let empty = NSMenuItem(title: "请在 QuickShelf 中启用文件类型…",
                                   action: #selector(openHostSettings(_:)), keyEquivalent: "")
            empty.target = self
            submenu.addItem(empty)
        } else {
            for (index, preset) in menuSnapshot.enumerated() {
                let item = NSMenuItem(title: preset.displayName,
                                      action: #selector(createFile(_:)), keyEquivalent: "")
                item.target = self
                item.tag = index
                item.image = icon(for: preset)
                submenu.addItem(item)
            }
            submenu.addItem(.separator())
            let customize = NSMenuItem(title: "管理文件类型…",
                                       action: #selector(openHostSettings(_:)), keyEquivalent: "")
            customize.target = self
            submenu.addItem(customize)
        }
        parent.submenu = submenu
        root.addItem(parent)
        return root
    }

    private func icon(for preset: FileTypePreset) -> NSImage? {
        let symbol: String
        switch preset.fileExtension {
        case "swift": symbol = "swift"
        case "py", "js", "ts", "sh": symbol = "chevron.left.forwardslash.chevron.right"
        case "json", "yml", "xml": symbol = "curlybraces"
        case "md", "txt": symbol = "doc.text"
        default: symbol = "doc"
        }
        return NSImage(systemSymbolName: symbol, accessibilityDescription: preset.displayName)
    }

    @objc private func createFile(_ sender: NSMenuItem) {
        guard menuSnapshot.indices.contains(sender.tag), let directory = targetDirectory() else {
            presentError("无法确定要创建文件的文件夹。")
            return
        }
        let preset = menuSnapshot[sender.tag]
        let scoped = directory.startAccessingSecurityScopedResource()
        defer { if scoped { directory.stopAccessingSecurityScopedResource() } }

        let output = FileNameGenerator.uniqueURL(in: directory, preset: preset)
        do {
            try Data().write(to: output, options: .withoutOverwriting)
            SharedSettings.shared.finderActionUsed = true
            DistributedNotificationCenter.default().postNotificationName(
                SharedConstants.finderActionNotification, object: nil, userInfo: nil,
                deliverImmediately: true
            )
            NSWorkspace.shared.selectFile(output.path, inFileViewerRootedAtPath: directory.path)
        } catch {
            logger.error("Create failed: \(error.localizedDescription, privacy: .public)")
            DistributedNotificationCenter.default().postNotificationName(
                SharedConstants.finderErrorNotification,
                object: nil,
                userInfo: ["message": error.localizedDescription],
                deliverImmediately: true
            )
            presentError("无法创建文件：\(error.localizedDescription)")
        }
    }

    private func targetDirectory() -> URL? {
        let controller = FIFinderSyncController.default()
        if let selected = controller.selectedItemURLs(), selected.count == 1,
           isDirectory(selected[0]) { return selected[0] }
        guard let target = controller.targetedURL() else { return nil }
        return isDirectory(target) ? target : target.deletingLastPathComponent()
    }

    private func isDirectory(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    private func presentError(_ message: String) {
        NSSound.beep()
        let alert = NSAlert()
        alert.messageText = "QuickShelf 新建文件失败"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    @objc private func openHostSettings(_ sender: Any?) {
        SharedSettings.shared.pendingOpenSettings = true
        DistributedNotificationCenter.default().postNotificationName(
            SharedConstants.openSettingsNotification, object: nil, userInfo: nil,
            deliverImmediately: true
        )
        guard let appURL = hostAppURL() else { return }
        NSWorkspace.shared.open(appURL)
    }

    private func hostAppURL() -> URL? {
        Bundle(for: FinderSync.self).bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}
