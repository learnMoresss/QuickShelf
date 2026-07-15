import AppKit
import SwiftUI

extension Notification.Name {
    static let quickShelfPanelDidShow = Notification.Name("QuickShelfPanelDidShow")
}

final class QuickShelfPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class HistoryPanelController: NSObject {
    private let panel: QuickShelfPanel
    private let model: AppModel
    private nonisolated(unsafe) var eventMonitor: Any?
    private nonisolated(unsafe) var localMouseMonitor: Any?
    private nonisolated(unsafe) var globalMouseMonitor: Any?

    var usesNonactivatingPanel: Bool {
        panel.styleMask.contains(.nonactivatingPanel)
    }

    var isVisible: Bool { panel.isVisible }

    init(model: AppModel) {
        self.model = model
        panel = QuickShelfPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 560),
            styleMask: [.borderless, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.contentViewController = NSHostingController(
            rootView: HistoryPanelView(model: model, controller: self)
        )
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }
            return self.handle(event) ? nil : event
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }
            if event.window !== self.panel { self.hide() }
            return event
        }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in self?.hideWhenClickingOutside() }
        }
    }

    deinit {
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
    }

    func toggle() { panel.isVisible ? hide() : show() }

    func show() {
        positionPanel()
        panel.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .quickShelfPanelDidShow, object: nil)
    }

    func hide() {
        panel.resignKey()
        panel.orderOut(nil)
    }

    private func hideWhenClickingOutside() {
        guard panel.isVisible else { return }
        guard !panel.frame.contains(NSEvent.mouseLocation) else { return }
        hide()
    }

    private func positionPanel() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let origin = NSPoint(
            x: visible.midX - panel.frame.width / 2,
            y: visible.minY + 28
        )
        panel.setFrameOrigin(origin)
    }

    private func handle(_ event: NSEvent) -> Bool {
        switch event.keyCode {
        case 53:
            hide(); return true
        case 125:
            model.moveSelection(1); return true
        case 126:
            model.moveSelection(-1); return true
        case 36, 76:
            if let item = model.selectedItem() {
                AppServices.shared.paste(item, plainTextOnly: event.modifierFlags.contains(.shift))
            }
            return true
        case 18...26:
            let numbers: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5,
                                          22: 6, 26: 7, 28: 8, 25: 9]
            if let number = numbers[event.keyCode], let item = model.chooseNumber(number) {
                AppServices.shared.paste(item)
                return true
            }
            return false
        default:
            return false
        }
    }
}
