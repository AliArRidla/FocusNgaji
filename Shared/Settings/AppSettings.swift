//
//  AppSettings.swift
//  FocusNgaji
//
//  Typed wrapper over `UserDefaults` for app preferences (ARCHITECTURE.md §3,
//  Settings). Every key is namespaced with `focusngaji.`; reads fall back to
//  the documented default when a value is missing, has the wrong type, or is
//  an unknown raw value. `UserDefaults` is injectable so tests can use an
//  isolated suite and the widget can later point at an App Group suite.
//

import Foundation

final class AppSettings {
    /// Documented default values, used whenever a stored value is absent or unusable.
    enum Defaults {
        static let focusMinutes = 25
        static let shortBreakMinutes = 5
        static let longBreakMinutes = 20
        static let longBreakInterval = 4
        static let pileRange: PileRange = .today
        static let onboardingCompleted = false
        static let didSeedCategories = false
    }

    /// Namespaced `UserDefaults` keys.
    enum Key {
        static let prefix = "focusngaji."
        static let focusMinutes = prefix + "focusMinutes"
        static let shortBreakMinutes = prefix + "shortBreakMinutes"
        static let longBreakMinutes = prefix + "longBreakMinutes"
        static let longBreakInterval = prefix + "longBreakInterval"
        static let pileRange = prefix + "pileRange"
        static let selectedCategoryID = prefix + "selectedCategoryID"
        static let onboardingCompleted = prefix + "onboardingCompleted"
        static let didSeedCategories = prefix + "didSeedCategories"
    }

    private let defaults: UserDefaults

    /// - Parameter defaults: Backing store; defaults to `.standard`.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: Durations & cycles

    /// Default focus duration in minutes (default 25).
    var focusMinutes: Int {
        get { int(forKey: Key.focusMinutes, default: Defaults.focusMinutes) }
        set { defaults.set(newValue, forKey: Key.focusMinutes) }
    }

    /// Short break length in minutes (default 5).
    var shortBreakMinutes: Int {
        get { int(forKey: Key.shortBreakMinutes, default: Defaults.shortBreakMinutes) }
        set { defaults.set(newValue, forKey: Key.shortBreakMinutes) }
    }

    /// Long break length in minutes (default 20).
    var longBreakMinutes: Int {
        get { int(forKey: Key.longBreakMinutes, default: Defaults.longBreakMinutes) }
        set { defaults.set(newValue, forKey: Key.longBreakMinutes) }
    }

    /// Completed focus sessions before a long break is due (default 4).
    var longBreakInterval: Int {
        get { int(forKey: Key.longBreakInterval, default: Defaults.longBreakInterval) }
        set { defaults.set(newValue, forKey: Key.longBreakInterval) }
    }

    // MARK: Home & selection

    /// Window of sessions shown in the Home tomato pile (default `.today`).
    var pileRange: PileRange {
        get {
            guard let raw = defaults.string(forKey: Key.pileRange),
                  let range = PileRange(rawValue: raw) else {
                return Defaults.pileRange
            }
            return range
        }
        set { defaults.set(newValue.rawValue, forKey: Key.pileRange) }
    }

    /// Last category picked on Home, or `nil` when unset or malformed
    /// (callers fall back to the first category).
    var selectedCategoryID: UUID? {
        get {
            guard let raw = defaults.string(forKey: Key.selectedCategoryID) else { return nil }
            return UUID(uuidString: raw)
        }
        set {
            if let newValue {
                defaults.set(newValue.uuidString, forKey: Key.selectedCategoryID)
            } else {
                defaults.removeObject(forKey: Key.selectedCategoryID)
            }
        }
    }

    // MARK: Lifecycle flags

    /// Whether the two-page onboarding has been completed (default `false`).
    var onboardingCompleted: Bool {
        get { bool(forKey: Key.onboardingCompleted, default: Defaults.onboardingCompleted) }
        set { defaults.set(newValue, forKey: Key.onboardingCompleted) }
    }

    /// Whether the four default categories have been seeded once (default `false`).
    var didSeedCategories: Bool {
        get { bool(forKey: Key.didSeedCategories, default: Defaults.didSeedCategories) }
        set { defaults.set(newValue, forKey: Key.didSeedCategories) }
    }

    // MARK: Typed reads

    private func int(forKey key: String, default defaultValue: Int) -> Int {
        defaults.object(forKey: key) as? Int ?? defaultValue
    }

    private func bool(forKey key: String, default defaultValue: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultValue
    }
}
