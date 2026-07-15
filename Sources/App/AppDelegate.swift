import AppKit
import Defaults
import KeyboardShortcuts
import Sparkle

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let updater = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = updater
        AppServices.shared.start()
        configureShortcut()
        configureStatusItem()
        observeFinderExtension()

        if SharedSettings.shared.pendingOpenSettings {
            SharedSettings.shared.pendingOpenSettings = false
            SettingsWindowController.shared.show(tab: .finder)
        } else if !Defaults[.onboardingCompleted] {
            OnboardingWindowController.shared.show()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationDidBecomeActive(_ notification: Notification) {
        AppServices.shared.model.permissions.refresh()
    }

    private func configureShortcut() {
        KeyboardShortcuts.onKeyDown(for: .showHistory) {
            Task { @MainActor in AppServices.shared.showHistory() }
        }
    }

    private func configureStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = StatusBarLogo.image
        statusItem.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu(title: "QuickShelf")
        menu.delegate = self
        menu.addItem(withTitle: "打开剪贴板历史  ⌥V",
                     action: #selector(showHistory), keyEquivalent: "")
        menu.addItem(.separator())
        let pause = NSMenuItem(title: Defaults[.capturePaused] ? "继续采集" : "暂停采集",
                               action: #selector(toggleCapture), keyEquivalent: "")
        pause.state = Defaults[.capturePaused] ? .on : .off
        menu.addItem(pause)
        menu.addItem(withTitle: "设置…", action: #selector(showSettings), keyEquivalent: ",")
        menu.addItem(withTitle: "权限与诊断…", action: #selector(showOnboarding), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 QuickShelf", action: #selector(quit), keyEquivalent: "q")
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu.items.indices.contains(2) else { return }
        let pause = menu.items[2]
        pause.title = Defaults[.capturePaused] ? "继续采集" : "暂停采集"
        pause.state = Defaults[.capturePaused] ? .on : .off
    }

    @objc private func showHistory() { AppServices.shared.showHistory() }
    @objc private func showSettings() { SettingsWindowController.shared.show() }
    @objc private func showOnboarding() { OnboardingWindowController.shared.show() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func toggleCapture() {
        AppServices.shared.model.capturePaused.toggle()
    }

    private func observeFinderExtension() {
        DistributedNotificationCenter.default().addObserver(
            forName: SharedConstants.finderActionNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                AppServices.shared.model.permissions.refresh()
                AppServices.shared.model.showNotice("Finder 新建文件已验证")
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: SharedConstants.finderErrorNotification, object: nil, queue: .main
        ) { notification in
            let message = notification.userInfo?["message"] as? String ?? "未知错误"
            Task { @MainActor in AppServices.shared.model.showNotice("Finder：\(message)") }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: SharedConstants.openSettingsNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                SharedSettings.shared.pendingOpenSettings = false
                SettingsWindowController.shared.show(tab: .finder)
            }
        }
    }
}
