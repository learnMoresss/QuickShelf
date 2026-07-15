import Foundation

final class SharedSettings: @unchecked Sendable {
    private enum Key {
        static let presets = "fileTypePresets.v1"
        static let finderActionUsed = "finderActionUsed"
        static let pendingOpenSettings = "pendingOpenSettings"
    }

    static let shared = SharedSettings()
    private let defaults: UserDefaults

    init(defaults: UserDefaults? = nil) {
        if let defaults {
            self.defaults = defaults
        } else {
            self.defaults = UserDefaults(suiteName: SharedConstants.sharedDefaultsSuite) ?? .standard
        }
    }

    var presets: [FileTypePreset] {
        get {
            guard let data = defaults.data(forKey: Key.presets),
                  let decoded = try? JSONDecoder().decode([FileTypePreset].self, from: data),
                  !decoded.isEmpty else {
                let seeded = FileTypePreset.defaults
                self.presets = seeded
                return seeded
            }
            return decoded.sorted { $0.sortOrder < $1.sortOrder }
        }
        set {
            let normalized = newValue.enumerated().map { index, value in
                var copy = value
                copy.sortOrder = index
                return copy
            }
            if let data = try? JSONEncoder().encode(normalized) {
                defaults.set(data, forKey: Key.presets)
                defaults.synchronize()
            }
        }
    }

    var finderActionUsed: Bool {
        get { defaults.bool(forKey: Key.finderActionUsed) }
        set {
            defaults.set(newValue, forKey: Key.finderActionUsed)
            defaults.synchronize()
        }
    }

    var pendingOpenSettings: Bool {
        get { defaults.bool(forKey: Key.pendingOpenSettings) }
        set {
            defaults.set(newValue, forKey: Key.pendingOpenSettings)
            defaults.synchronize()
        }
    }

    var isAvailable: Bool {
        let key = "appGroupProbe"
        let value = UUID().uuidString
        defaults.set(value, forKey: key)
        return defaults.string(forKey: key) == value
    }
}
