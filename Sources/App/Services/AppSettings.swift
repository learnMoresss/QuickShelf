import Defaults
import Foundation

extension Defaults.Keys {
    static let capturePaused = Key<Bool>("capturePaused", default: false)
    static let ignoredApplications = Key<[String]>(
        "ignoredApplications",
        default: [
            "com.1password.1password", "com.bitwarden.desktop",
            "org.keepassxc.keepassxc", "com.apple.Passwords"
        ]
    )
    static let onboardingCompleted = Key<Bool>("onboardingCompleted", default: false)
}
