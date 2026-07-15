import Defaults
import SwiftUI

@MainActor
final class OnboardingWindowController {
    static let shared = OnboardingWindowController()
    private var window: NSWindow?

    func show() {
        if let window { window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 610),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.title = "QuickShelf 设置"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 760, height: 610)
        window.contentViewController = NSHostingController(
            rootView: OnboardingView(model: AppServices.shared.model) { [weak window] in
                Defaults[.onboardingCompleted] = true
                window?.close()
            }
        )
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }
}

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    let onComplete: () -> Void

    private var permissions: PermissionService { model.permissions }

    var body: some View {
        HStack(spacing: 0) {
            brandColumn
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("设置使用权限").font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("只申请自动粘贴和 Finder 右键所需的系统权限，稍后也可以修改。")
                        .foregroundStyle(.secondary)
                }
                PermissionStep(number: 1, title: "允许自动粘贴",
                               detail: accessibilityDetail,
                               isComplete: permissions.isAccessibilityGranted,
                               buttonTitle: "前往授权",
                               action: permissions.requestAccessibility)
                PermissionStep(number: 2, title: "Finder 右键菜单",
                               detail: finderStepDetail,
                               isComplete: permissions.isFinderExtensionEnabled,
                               buttonTitle: finderButtonTitle,
                               action: finderAction)
                PermissionStep(number: 3, title: "登录时自动启动",
                               detail: loginItemDetail,
                               isComplete: permissions.launchAtLoginEnabled,
                               buttonTitle: permissions.launchAtLoginRequiresApproval ? "打开登录项设置" : "启用",
                               action: permissions.launchAtLoginRequiresApproval
                                   ? permissions.openLoginItemsSettings
                                   : permissions.enableLaunchAtLogin)
                Spacer()
                HStack {
                    Button("测试 ⌥V 面板") { AppServices.shared.showHistory() }
                    Button("打开 Finder 测试右键") { permissions.openFinderTestFolder() }
                    Spacer()
                    Button("开始使用", action: onComplete)
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }
            }
            .padding(32)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(width: 760, height: 610)
        .overlay(alignment: .topLeading) {
            Text("QuickShelf 设置")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.leading, 84)
                .padding(.top, 9)
        }
        .onAppear { permissions.refresh() }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            permissions.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            permissions.refresh()
        }
    }

    private var finderStepDetail: String {
        if permissions.isFinderExtensionEnabled {
            return "QuickShelf Finder 扩展已经启用。"
        }
        if permissions.hasAnotherInstalledCopy {
            return "“应用程序”里已有 QuickShelf，但当前运行的是 \(permissions.currentLocationDescription)。请先切换到已安装版本。"
        }
        if permissions.isInApplications {
            return "打开后选择“扩展”→“访达”→“显示细节”，再开启 QuickShelf。"
        }
        return "尚未检测到已安装版本。先把 QuickShelf.app 拖入“应用程序”，再从那里打开。"
    }

    private var accessibilityDetail: String {
        if permissions.isAccessibilityGranted {
            return "当前版本已获得辅助功能权限，只在选择历史项后发送一次 ⌘V。"
        }
        return "当前版本尚未生效。如果系统列表里的 QuickShelf 已开启，请将开关关闭再开启一次。"
    }

    private var loginItemDetail: String {
        if let error = permissions.launchAtLoginError {
            return "登录项启用失败：\(error)"
        }
        if permissions.launchAtLoginEnabled {
            return "已加入“登录时打开”。不需要、也不会申请“App 后台活动”权限。"
        }
        if permissions.launchAtLoginRequiresApproval {
            return "系统正在等待你批准“登录时打开”；这与“App 后台活动”无关。"
        }
        return "可选。启用后登录系统时自动打开；不需要“App 后台活动”权限。"
    }

    private var finderButtonTitle: String {
        if permissions.hasAnotherInstalledCopy { return "切换到已安装版本" }
        if permissions.isInApplications { return "打开 Finder 扩展设置" }
        return "打开应用程序文件夹"
    }

    private var finderAction: () -> Void {
        if permissions.hasAnotherInstalledCopy {
            return permissions.switchToInstalledApplication
        }
        if permissions.isInApplications {
            return permissions.openFinderExtensionSettings
        }
        return permissions.openApplicationsFolder
    }

    private var brandColumn: some View {
        VStack(alignment: .leading, spacing: 18) {
            BrandMark(size: 72)
            Spacer()
            Text("QuickShelf")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("复制过的内容，随时取回。\n空白文件，右键即建。")
                .font(.title3).foregroundStyle(.white.opacity(0.7)).lineSpacing(5)
            Text("⌥ V")
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(.white)
        }
        .padding(30)
        .frame(width: 245)
        .frame(maxHeight: .infinity, alignment: .leading)
        .background(Color(red: 0.10, green: 0.11, blue: 0.13))
    }
}

private struct PermissionStep: View {
    let number: Int
    let title: String
    let detail: String
    let isComplete: Bool
    let buttonTitle: String
    var isActionDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(isComplete ? Color.green : Color.accentColor).frame(width: 26, height: 26)
                Image(systemName: isComplete ? "checkmark" : "\(number).circle.fill")
                    .font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button(isComplete ? "已完成" : buttonTitle, action: action)
                .buttonStyle(.bordered).disabled(isComplete || isActionDisabled)
        }
    }
}
