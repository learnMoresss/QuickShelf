import AppKit
import Defaults
import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var items: [ClipboardItemRecord] = []
    @Published var searchText = "" { didSet { reload() } }
    @Published var selectedID: String?
    @Published var notice: String?
    @Published private(set) var storageSummary = StorageSummary(itemCount: 0, byteCount: 0)
    @Published var filePresets: [FileTypePreset]
    @Published var capturePaused: Bool {
        didSet { Defaults[.capturePaused] = capturePaused }
    }

    let permissions = PermissionService()
    private let database: AppDatabase
    private var noticeTask: Task<Void, Never>?

    init(database: AppDatabase) {
        self.database = database
        filePresets = SharedSettings.shared.presets
        capturePaused = Defaults[.capturePaused]
        reload()
    }

    func record(_ capture: CapturedClipboard) {
        do {
            let item = try database.upsert(capture)
            reload()
            selectedID = item.id
        } catch {
            showNotice("无法保存剪贴板：\(error.localizedDescription)")
        }
    }

    func reload() {
        do {
            items = try database.fetchItems(search: searchText)
            storageSummary = try database.summary()
            if selectedID == nil || !items.contains(where: { $0.id == selectedID }) {
                selectedID = items.first?.id
            }
        } catch {
            showNotice("读取历史失败：\(error.localizedDescription)")
        }
    }

    func togglePin(_ item: ClipboardItemRecord) {
        do { try database.togglePin(id: item.id); reload() }
        catch { showNotice("固定失败：\(error.localizedDescription)") }
    }

    func delete(_ item: ClipboardItemRecord) {
        do { try database.delete(id: item.id); reload() }
        catch { showNotice("删除失败：\(error.localizedDescription)") }
    }

    func clearUnpinned() {
        do { try database.clearUnpinned(); reload(); showNotice("已清除未固定记录") }
        catch { showNotice("清除失败：\(error.localizedDescription)") }
    }

    func clearAll() {
        do { try database.clearAll(); reload(); showNotice("历史记录已清空") }
        catch { showNotice("清空失败：\(error.localizedDescription)") }
    }

    func moveSelection(_ offset: Int) {
        guard !items.isEmpty else { selectedID = nil; return }
        let current = items.firstIndex(where: { $0.id == selectedID }) ?? 0
        selectedID = items[min(max(current + offset, 0), items.count - 1)].id
    }

    func selectedItem() -> ClipboardItemRecord? {
        items.first(where: { $0.id == selectedID })
    }

    func previewImage(for item: ClipboardItemRecord) -> NSImage? {
        guard item.clipboardKind == .image,
              let path = try? database.representations(for: item.id)
                .first(where: { $0.filePath != nil })?.filePath else { return nil }
        return NSImage(contentsOfFile: path)
    }

    func chooseNumber(_ number: Int) -> ClipboardItemRecord? {
        guard items.indices.contains(number - 1) else { return nil }
        selectedID = items[number - 1].id
        return items[number - 1]
    }

    func savePresets() {
        SharedSettings.shared.presets = filePresets
        filePresets = SharedSettings.shared.presets
        showNotice("Finder 文件类型已更新")
    }

    func addPreset(name: String, extension ext: String) -> Bool {
        guard FileTypePreset.isValidExtension(ext) else {
            showNotice("扩展名只能包含字母、数字、点、加号、减号或下划线")
            return false
        }
        let normalized = FileTypePreset.normalizedExtension(ext)
        guard !filePresets.contains(where: { $0.fileExtension == normalized }) else {
            showNotice("这个扩展名已经存在")
            return false
        }
        filePresets.append(FileTypePreset(
            displayName: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? normalized.uppercased() : name.trimmingCharacters(in: .whitespacesAndNewlines),
            fileExtension: normalized,
            sortOrder: filePresets.count
        ))
        savePresets()
        return true
    }

    func removePreset(_ preset: FileTypePreset) {
        filePresets.removeAll { $0.id == preset.id }
        savePresets()
    }

    func movePreset(_ preset: FileTypePreset, offset: Int) {
        guard let index = filePresets.firstIndex(where: { $0.id == preset.id }) else { return }
        let destination = min(max(index + offset, 0), filePresets.count - 1)
        guard destination != index else { return }
        let value = filePresets.remove(at: index)
        filePresets.insert(value, at: destination)
        savePresets()
    }

    func showNotice(_ message: String) {
        noticeTask?.cancel()
        notice = message
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }
}
