import Foundation
import SwiftUI

nonisolated protocol PreferencesStore: Sendable {
    var colorSchemePreference: ColorSchemePreference { get }
    func setColorSchemePreference(_ value: ColorSchemePreference)
}

enum ColorSchemePreference: String, CaseIterable, Sendable {
    case system
    case light
    case dark

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var swiftUIColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

// UserDefaults access is thread-safe per Apple documentation.
nonisolated final class UserDefaultsPreferencesStore: PreferencesStore, @unchecked Sendable {
    private let defaults: UserDefaults
    private let colorSchemeKey = "colorSchemePreference"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var colorSchemePreference: ColorSchemePreference {
        guard let raw = defaults.string(forKey: colorSchemeKey),
              let value = ColorSchemePreference(rawValue: raw) else {
            return .system
        }
        return value
    }

    func setColorSchemePreference(_ value: ColorSchemePreference) {
        defaults.set(value.rawValue, forKey: colorSchemeKey)
    }
}
