import Foundation

enum SharedConstants {
    /// A regular preferences suite shared by the host and Finder extension.
    /// QuickShelf is distributed outside the Mac App Store, so this avoids an
    /// App Group entitlement and works with local ad-hoc signing.
    static let sharedDefaultsSuite = "com.blacktom.QuickShelf.shared"

    static let finderActionNotification = Notification.Name("com.blacktom.QuickShelf.finderActionUsed")
    static let finderErrorNotification = Notification.Name("com.blacktom.QuickShelf.finderActionError")
    static let openSettingsNotification = Notification.Name("com.blacktom.QuickShelf.openSettings")
}
