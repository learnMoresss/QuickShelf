import ApplicationServices
import AppKit
import FinderSync
import Foundation
import ServiceManagement

@MainActor
final class PermissionService: ObservableObject {
    @Published private(set) var isInApplications = false
    @Published private(set) var installedApplicationURL: URL?
    @Published private(set) var currentLocationDescription = "当前副本"
    @Published private(set) var isFinderExtensionEnabled = false
    @Published private(set) var isAccessibilityGranted = false
    @Published private(set) var hasUsedFinderAction = false
    @Published private(set) var launchAtLoginEnabled = false
    @Published private(set) var launchAtLoginRequiresApproval = false
    @Published private(set) var launchAtLoginError: String?

    init() { refresh() }

    var hasAnotherInstalledCopy: Bool {
        !isInApplications && installedApplicationURL != nil
    }

    func refresh() {
        let currentURL = Bundle.main.bundleURL.standardizedResolvedURL
        isInApplications = applicationDirectories.contains { directory in
            contains(currentURL, in: directory)
        }
        installedApplicationURL = isInApplications ? currentURL : findInstalledCopy()
        currentLocationDescription = friendlyLocation(for: currentURL)
        isFinderExtensionEnabled = FIFinderSyncController.isExtensionEnabled
        isAccessibilityGranted = AccessibilityPermission.canPostKeyboardEvents
        hasUsedFinderAction = SharedSettings.shared.finderActionUsed
        let loginStatus = SMAppService.mainApp.status
        launchAtLoginEnabled = loginStatus == .enabled
        launchAtLoginRequiresApproval = loginStatus == .requiresApproval
    }

    func openFinderExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    func switchToInstalledApplication() {
        guard let destination = installedApplicationURL else {
            openApplicationsFolder()
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: destination, configuration: configuration) { _, error in
            Task { @MainActor in
                if let error {
                    let alert = NSAlert()
                    alert.messageText = "无法打开已安装的 QuickShelf"
                    alert.informativeText = error.localizedDescription
                    alert.addButton(withTitle: "好")
                    alert.runModal()
                } else {
                    NSApp.terminate(nil)
                }
            }
        }
    }

    func openApplicationsFolder() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
    }

    func requestAccessibility() {
        _ = AccessibilityPermission.request()
        refresh()
    }

    func enableLaunchAtLogin() {
        do {
            try SMAppService.mainApp.register()
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = error.localizedDescription
        }
        refresh()
        if launchAtLoginRequiresApproval {
            openLoginItemsSettings()
        }
    }

    func openLoginItemsSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func openFinderTestFolder() {
        let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        NSWorkspace.shared.open(folder)
    }

    func restartFinder() {
        let alert = NSAlert()
        alert.messageText = "重新启动 Finder？"
        alert.informativeText = "所有 Finder 窗口会短暂关闭并由系统自动恢复。"
        alert.addButton(withTitle: "重新启动")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder")
            .forEach { _ = $0.forceTerminate() }
    }

    private var applicationDirectories: [URL] {
        FileManager.default.urls(for: .applicationDirectory, in: .allDomainsMask)
            .map(\.standardizedResolvedURL)
    }

    private func findInstalledCopy() -> URL? {
        let bundleIdentifier = Bundle.main.bundleIdentifier
        for directory in applicationDirectories {
            let candidate = directory.appendingPathComponent("QuickShelf.app", isDirectory: true)
                .standardizedResolvedURL
            guard FileManager.default.fileExists(atPath: candidate.path),
                  Bundle(url: candidate)?.bundleIdentifier == bundleIdentifier else { continue }
            return candidate
        }
        return nil
    }

    private func contains(_ item: URL, in directory: URL) -> Bool {
        var relationship = FileManager.URLRelationship.other
        do {
            try FileManager.default.getRelationship(
                &relationship,
                ofDirectoryAt: directory,
                toItemAt: item
            )
            return relationship == .contains || relationship == .same
        } catch {
            let root = directory.path.hasSuffix("/") ? directory.path : directory.path + "/"
            return item.path.hasPrefix(root)
        }
    }

    private func friendlyLocation(for url: URL) -> String {
        let path = url.path
        if path.contains("/DerivedData/") { return "Xcode 调试版" }
        if path.hasPrefix("/Volumes/") { return "安装镜像中的副本" }
        if path.contains("/Downloads/") { return "下载目录中的副本" }
        if path.contains("/build/") { return "项目构建目录中的副本" }
        return "“\(url.deletingLastPathComponent().lastPathComponent)”中的副本"
    }
}

private extension URL {
    var standardizedResolvedURL: URL {
        resolvingSymlinksInPath().standardizedFileURL
    }
}
