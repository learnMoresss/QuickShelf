import Defaults
import FinderSync
import KeyboardShortcuts
import LaunchAtLogin
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "通用"
    case finder = "Finder 新建文件"
    case privacy = "隐私与存储"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .finder: "folder.badge.plus"
        case .privacy: "hand.raised"
        }
    }
}

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?
    private var selectedTab: SettingsTab = .general

    func show(tab: SettingsTab = .general) {
        selectedTab = tab
        let root = SettingsRootView(model: AppServices.shared.model, initialTab: tab)
        if let window {
            window.contentViewController = NSHostingController(rootView: root)
            window.makeKeyAndOrderFront(nil)
        } else {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 760, height: 540),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false
            )
            window.title = "QuickShelf 设置"
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: root)
            window.center()
            self.window = window
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct SettingsRootView: View {
    @ObservedObject var model: AppModel
    @State private var selection: SettingsTab

    init(model: AppModel, initialTab: SettingsTab) {
        self.model = model
        _selection = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsTab.allCases, selection: $selection) { tab in
                Label(tab.rawValue, systemImage: tab.symbol).tag(tab)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
        } detail: {
            Group {
                switch selection {
                case .general: GeneralSettingsView(model: model)
                case .finder: FinderSettingsView(model: model)
                case .privacy: PrivacySettingsView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(28)
        }
        .frame(minWidth: 720, minHeight: 500)
    }
}

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            VStack(alignment: .leading, spacing: 12) { content }
                .padding(16)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

private struct GeneralSettingsView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("通用").font(.largeTitle.bold())
            SettingsSection(title: "快捷键") {
                KeyboardShortcuts.Recorder("打开剪贴板历史", name: .showHistory)
                Text("默认是 ⌥V；如与其他应用冲突，可在这里重新录制。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            SettingsSection(title: "运行") {
                LaunchAtLogin.Toggle("登录时自动启动")
                Toggle("暂停采集剪贴板", isOn: $model.capturePaused)
            }
            Spacer()
        }
    }
}

private struct FinderSettingsView: View {
    @ObservedObject var model: AppModel
    @State private var name = ""
    @State private var ext = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Finder 新建文件").font(.largeTitle.bold())
                    Text(model.permissions.isFinderExtensionEnabled ? "扩展已启用" : "扩展尚未启用")
                        .foregroundStyle(model.permissions.isFinderExtensionEnabled ? .green : .orange)
                }
                Spacer()
                if model.permissions.hasAnotherInstalledCopy {
                    Button("切换到已安装版本") {
                        model.permissions.switchToInstalledApplication()
                    }
                } else {
                    Button("打开 Finder 扩展设置") {
                        model.permissions.openFinderExtensionSettings()
                    }
                }
                Button("重新启动 Finder") { model.permissions.restartFinder() }
            }
            List {
                ForEach(Array(model.filePresets.enumerated()), id: \.element.id) { index, preset in
                    HStack {
                        Toggle("", isOn: Binding(
                            get: { model.filePresets[index].isEnabled },
                            set: { model.filePresets[index].isEnabled = $0; model.savePresets() }
                        )).labelsHidden()
                        Image(systemName: "doc").foregroundStyle(.secondary)
                        Text(preset.displayName)
                        Spacer()
                        Text(preset.fileExtension.isEmpty ? "无扩展名" : ".\(preset.fileExtension)")
                            .font(.callout.monospaced()).foregroundStyle(.secondary)
                        Button { model.movePreset(preset, offset: -1) } label: { Image(systemName: "chevron.up") }
                            .buttonStyle(.plain).disabled(index == 0)
                        Button { model.movePreset(preset, offset: 1) } label: { Image(systemName: "chevron.down") }
                            .buttonStyle(.plain).disabled(index == model.filePresets.count - 1)
                        Button { model.removePreset(preset) } label: { Image(systemName: "trash") }
                            .buttonStyle(.plain)
                    }.padding(.vertical, 3)
                }
            }
            HStack {
                TextField("显示名称", text: $name).frame(width: 160)
                TextField("扩展名，例如 toml", text: $ext).frame(width: 180)
                Button("添加") {
                    if model.addPreset(name: name, extension: ext) { name = ""; ext = "" }
                }.disabled(ext.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear { model.permissions.refresh() }
    }
}

private struct PrivacySettingsView: View {
    @ObservedObject var model: AppModel
    @State private var ignored = Defaults[.ignoredApplications].joined(separator: "\n")

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("隐私与存储").font(.largeTitle.bold())
            SettingsSection(title: "容量") {
                HStack {
                    Label("\(model.storageSummary.itemCount) / 500 条", systemImage: "list.bullet")
                    Spacer()
                    Label(ByteCountFormatter.string(fromByteCount: model.storageSummary.byteCount,
                                                    countStyle: .file) + " / 250 MB",
                          systemImage: "externaldrive")
                }
                ProgressView(value: min(Double(model.storageSummary.byteCount) /
                                        Double(AppDatabase.maxBytes), 1))
                HStack {
                    Button("清除未固定记录", action: model.clearUnpinned)
                    Button("清空全部历史", role: .destructive, action: model.clearAll)
                }
            }
            SettingsSection(title: "忽略应用") {
                Text("每行填写一个 Bundle ID。密码管理器已默认加入；带 concealed/transient 标记的内容始终不会保存。")
                    .font(.callout).foregroundStyle(.secondary)
                TextEditor(text: $ignored)
                    .font(.system(.body, design: .monospaced)).frame(height: 110)
                    .onChange(of: ignored) { value in
                        Defaults[.ignoredApplications] = value.split(whereSeparator: \.isNewline).map(String.init)
                    }
            }
            Spacer()
        }
    }
}

extension KeyboardShortcuts.Name {
    static let showHistory = Self("showHistory", initial: .init(.v, modifiers: [.option]))
}
