import ApplicationServices
import CoreGraphics

enum AccessibilityPermission {
    /// Posting a synthetic ⌘V is the capability QuickShelf actually needs.
    /// On newer macOS releases this can be granted even when the legacy AX
    /// preflight call temporarily reports a stale value.
    static var canPostKeyboardEvents: Bool {
        CGPreflightPostEventAccess() || AXIsProcessTrusted()
    }

    static var canInspectFocusedElement: Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    static func request() -> Bool {
        let postAccess = CGRequestPostEventAccess()
        let axAccess = AXIsProcessTrustedWithOptions(
            ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        )
        return postAccess || axAccess
    }
}
