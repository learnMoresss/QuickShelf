import Foundation

@MainActor
final class AppServices {
    static let shared = AppServices()

    let database: AppDatabase
    let model: AppModel
    let pasteService = PasteService()
    lazy var monitor = ClipboardMonitor { [weak model] capture in model?.record(capture) }
    lazy var panelController = HistoryPanelController(model: model)

    private init() {
        do { database = try AppDatabase() }
        catch { fatalError("QuickShelf database failed: \(error)") }
        model = AppModel(database: database)
        pasteService.onNotice = { [weak model] message in model?.showNotice(message) }
    }

    func start() {
        pasteService.panelController = panelController
        pasteService.startObservingSourceApplications()
        monitor.start()
    }

    func showHistory() {
        if !panelController.isVisible {
            // This must happen synchronously before the panel becomes key.
            pasteService.capturePasteTarget()
        }
        model.reload()
        panelController.toggle()
    }

    func paste(_ item: ClipboardItemRecord, plainTextOnly: Bool = false) {
        pasteService.paste(item: item, database: database, monitor: monitor,
                           plainTextOnly: plainTextOnly)
    }
}
