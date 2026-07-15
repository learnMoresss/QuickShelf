import ApplicationServices
import AppKit
import Foundation

@MainActor
final class PasteService {
    static let pasteEventFlags = CGEventFlags(
        rawValue: CGEventFlags.maskCommand.rawValue | 0x000008
    )

    weak var panelController: HistoryPanelController?
    private(set) var sourceApplication: NSRunningApplication?
    private var sourceFocusedWindow: AXUIElement?
    private var sourceFocusedElement: AXUIElement?
    private var activationObserver: NSObjectProtocol?
    var onNotice: ((String) -> Void)?

    func startObservingSourceApplications() {
        guard activationObserver == nil else { return }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication else { return }
            Task { @MainActor in self?.remember(application: application) }
        }
        rememberSourceApplication()
    }

    func rememberSourceApplication() {
        capturePasteTarget()
    }

    func capturePasteTarget() {
        let app = NSWorkspace.shared.frontmostApplication
        guard let app else { return }
        remember(application: app)
    }

    private func remember(application app: NSRunningApplication) {
        guard app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }

        sourceApplication = app
        guard AccessibilityPermission.canInspectFocusedElement else {
            sourceFocusedWindow = nil
            sourceFocusedElement = nil
            return
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        sourceFocusedWindow = copyElementAttribute(
            from: appElement,
            attribute: kAXFocusedWindowAttribute as CFString
        )
        sourceFocusedElement = copyElementAttribute(
            from: appElement,
            attribute: kAXFocusedUIElementAttribute as CFString
        ) ?? copyElementAttribute(
            from: AXUIElementCreateSystemWide(),
            attribute: kAXFocusedUIElementAttribute as CFString
        )
    }

    func paste(item: ClipboardItemRecord, database: AppDatabase,
               monitor: ClipboardMonitor, plainTextOnly: Bool) {
        guard let representations = try? database.representations(for: item.id) else { return }
        let pasteboard = NSPasteboard.general
        guard rewritePasteboard(
            pasteboard,
            item: item,
            representations: representations,
            database: database,
            plainTextOnly: plainTextOnly
        ) else {
            onNotice?("这条历史内容已失效，无法复制")
            return
        }

        monitor.syncChangeCount()

        guard AccessibilityPermission.canPostKeyboardEvents else {
            onNotice?("内容已复制；辅助功能尚未对当前版本生效，无法自动粘贴")
            return
        }

        panelController?.hide()
        restoreSourceAndPaste()
    }

    @discardableResult
    func rewritePasteboard(
        _ pasteboard: NSPasteboard,
        item: ClipboardItemRecord,
        representations: [ClipboardRepresentationRecord],
        database: AppDatabase,
        plainTextOnly: Bool
    ) -> Bool {
        pasteboard.clearContents()
        var wrote = false

        if item.clipboardKind == .files, !plainTextOnly {
            let fileItems: [NSPasteboardItem] = representations.compactMap { representation in
                guard representation.type == NSPasteboard.PasteboardType.fileURL.rawValue,
                      let value = representation.textValue else { return nil }
                let pasteboardItem = NSPasteboardItem()
                pasteboardItem.setString(value, forType: .fileURL)
                return pasteboardItem
            }
            if !fileItems.isEmpty {
                wrote = pasteboard.writeObjects(fileItems)
            }
        } else {
            // Maccy writes each representation directly to NSPasteboard. Using
            // writeObjects for formatted text can make some apps paste twice.
            for representation in representations {
                let type = NSPasteboard.PasteboardType(representation.type)
                if plainTextOnly && type != .string { continue }
                if let text = representation.textValue {
                    wrote = pasteboard.setString(text, forType: type) || wrote
                } else if let path = representation.filePath,
                          let data = database.blobStore.data(at: path) {
                    wrote = pasteboard.setData(data, forType: type) || wrote
                }
            }
        }

        guard wrote else { return false }
        pasteboard.setString("", forType: ClipboardMonitor.internalType)
        return true
    }

    private func restoreSourceAndPaste(attempt: Int = 0) {
        guard let sourceApplication else {
            onNotice?("已复制；请回到原应用粘贴")
            return
        }

        guard !sourceApplication.isTerminated else {
            onNotice?("已复制；原应用已经退出")
            clearRememberedFocus()
            return
        }

        _ = sourceApplication.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])

        let isFrontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier
            == sourceApplication.processIdentifier
        if !isFrontmost && attempt < 12 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.restoreSourceAndPaste(attempt: attempt + 1)
            }
            return
        }

        guard isFrontmost else {
            onNotice?("已复制；无法返回原应用，请手动按 ⌘V")
            clearRememberedFocus()
            return
        }

        restoreAccessibilityFocus()
        waitForFocusAndPaste(attempt: 0)
    }

    private func waitForFocusAndPaste(attempt: Int) {
        if isSourceFocusRestored() || sourceFocusedElement == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                self.restoreAccessibilityFocus()
                self.postCommandV()
                self.clearRememberedFocus()
            }
            return
        }

        if attempt < 10 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                self.restoreAccessibilityFocus()
                self.waitForFocusAndPaste(attempt: attempt + 1)
            }
            return
        }

        onNotice?("已复制；未能恢复原输入框，请手动按 ⌘V")
        clearRememberedFocus()
    }

    private func restoreAccessibilityFocus() {
        if let sourceFocusedWindow {
            AXUIElementPerformAction(sourceFocusedWindow, kAXRaiseAction as CFString)
            AXUIElementSetAttributeValue(
                sourceFocusedWindow,
                kAXMainAttribute as CFString,
                kCFBooleanTrue
            )
            AXUIElementSetAttributeValue(
                sourceFocusedWindow,
                kAXFocusedAttribute as CFString,
                kCFBooleanTrue
            )
        }
        if let sourceFocusedElement {
            AXUIElementSetAttributeValue(
                sourceFocusedElement,
                kAXFocusedAttribute as CFString,
                kCFBooleanTrue
            )
        }
    }

    private func isSourceFocusRestored() -> Bool {
        guard let sourceApplication else { return false }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier
                == sourceApplication.processIdentifier else { return false }
        guard let sourceFocusedElement else { return true }
        guard let current = copyElementAttribute(
            from: AXUIElementCreateSystemWide(),
            attribute: kAXFocusedUIElementAttribute as CFString
        ) else { return false }
        if CFEqual(current, sourceFocusedElement) { return true }
        var currentPID: pid_t = 0
        var sourcePID: pid_t = 0
        AXUIElementGetPid(current, &currentPID)
        AXUIElementGetPid(sourceFocusedElement, &sourcePID)
        return currentPID == sourcePID && sourcePID == sourceApplication.processIdentifier
    }

    private func copyElementAttribute(from element: AXUIElement,
                                      attribute: CFString) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success,
              let value else { return nil }
        return (value as! AXUIElement)
    }

    private func clearRememberedFocus() {
        sourceApplication = nil
        sourceFocusedWindow = nil
        sourceFocusedElement = nil
    }

    private func postCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        source?.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )
        let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        down?.flags = Self.pasteEventFlags
        up?.flags = Self.pasteEventFlags
        down?.post(tap: .cgSessionEventTap)
        up?.post(tap: .cgSessionEventTap)
    }
}
