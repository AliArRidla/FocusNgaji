//
//  AppSettingsTests.swift
//  FocusNgajiTests
//
//  Covers the typed UserDefaults wrapper (ARCHITECTURE.md §3, Settings):
//  documented defaults, round-trips through an isolated suite, namespace
//  isolation, and fallbacks for malformed stored values.
//

import Foundation
import Testing
@testable import FocusNgaji

struct AppSettingsTests {

    @Test func defaultsWhenUnset() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        #expect(settings.focusMinutes == 25)
        #expect(settings.shortBreakMinutes == 5)
        #expect(settings.longBreakMinutes == 20)
        #expect(settings.longBreakInterval == 4)
        #expect(settings.pileRange == .today)
        #expect(settings.selectedCategoryID == nil)
        #expect(settings.onboardingCompleted == false)
        #expect(settings.didSeedCategories == false)
    }

    @Test func persistsValuesForTheNextLaunch() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let categoryID = UUID()
        let settings = AppSettings(defaults: defaults)

        settings.focusMinutes = 50
        settings.shortBreakMinutes = 10
        settings.longBreakMinutes = 30
        settings.longBreakInterval = 3
        settings.pileRange = .month
        settings.selectedCategoryID = categoryID
        settings.onboardingCompleted = true
        settings.didSeedCategories = true

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.focusMinutes == 50)
        #expect(reloaded.shortBreakMinutes == 10)
        #expect(reloaded.longBreakMinutes == 30)
        #expect(reloaded.longBreakInterval == 3)
        #expect(reloaded.pileRange == .month)
        #expect(reloaded.selectedCategoryID == categoryID)
        #expect(reloaded.onboardingCompleted == true)
        #expect(reloaded.didSeedCategories == true)
    }

    @Test func keysAreNamespacedWithFocusNgajiPrefix() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set(99, forKey: "focusMinutes")
        defaults.set("week", forKey: "pileRange")
        defaults.set(true, forKey: "onboardingCompleted")

        let settings = AppSettings(defaults: defaults)
        #expect(settings.focusMinutes == 25)
        #expect(settings.pileRange == .today)
        #expect(settings.onboardingCompleted == false)

        settings.focusMinutes = 40
        #expect(defaults.object(forKey: "focusngaji.focusMinutes") as? Int == 40)
        #expect(defaults.object(forKey: "focusMinutes") as? Int == 99)
    }

    @Test func pileRangeStoresItsRawString() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        settings.pileRange = .week
        #expect(defaults.string(forKey: "focusngaji.pileRange") == "week")

        settings.pileRange = .today
        #expect(defaults.string(forKey: "focusngaji.pileRange") == "today")
        #expect(PileRange.allCases.map(\.rawValue) == ["today", "week", "month"])
    }

    @Test func selectedCategoryIDRoundTripsAndClears() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let categoryID = UUID()
        let settings = AppSettings(defaults: defaults)

        settings.selectedCategoryID = categoryID
        #expect(AppSettings(defaults: defaults).selectedCategoryID == categoryID)

        settings.selectedCategoryID = nil
        #expect(defaults.object(forKey: "focusngaji.selectedCategoryID") == nil)
        #expect(settings.selectedCategoryID == nil)
    }

    @Test func malformedStoredValuesFallBackToDefaults() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("not-a-number", forKey: "focusngaji.focusMinutes")
        defaults.set("not-a-number", forKey: "focusngaji.longBreakInterval")
        defaults.set("decade", forKey: "focusngaji.pileRange")
        defaults.set("not-a-uuid", forKey: "focusngaji.selectedCategoryID")
        defaults.set("yes", forKey: "focusngaji.onboardingCompleted")
        defaults.set("yes", forKey: "focusngaji.didSeedCategories")

        let settings = AppSettings(defaults: defaults)
        #expect(settings.focusMinutes == 25)
        #expect(settings.longBreakInterval == 4)
        #expect(settings.pileRange == .today)
        #expect(settings.selectedCategoryID == nil)
        #expect(settings.onboardingCompleted == false)
        #expect(settings.didSeedCategories == false)
    }
}
