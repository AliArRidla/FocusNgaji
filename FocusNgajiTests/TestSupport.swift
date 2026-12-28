//
//  TestSupport.swift
//  FocusNgajiTests
//
//  Shared fixtures: a fresh in-memory SwiftData store and an isolated
//  UserDefaults suite per test, so no test depends on another's leftovers.
//

import Foundation
import SwiftData
import Testing
@testable import FocusNgaji

/// Creates a fresh in-memory SwiftData container holding the app's models.
func makeInMemoryContainer() throws -> ModelContainer {
    let configuration = ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
    return try ModelContainer(for: FocusCategory.self, FocusSession.self, configurations: configuration)
}

/// Creates an isolated `UserDefaults` suite plus its name for cleanup.
///
/// Call `defaults.removePersistentDomain(forName: suiteName)` in a `defer`
/// block to remove the suite from the simulator once the test finishes.
func makeIsolatedDefaults() throws -> (defaults: UserDefaults, suiteName: String) {
    let suiteName = "FocusNgajiTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    return (defaults, suiteName)
}

/// Fixed UTC Gregorian calendar (weeks start Monday) so rule tests never
/// depend on the host's time zone or locale (ARCHITECTURE.md §10).
func makeRuleCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
    calendar.firstWeekday = 2
    return calendar
}

/// A detached `FocusSession` for the pure-rule tests: no store, no context,
/// just the fields the rules read.
func makeRuleSession(
    sessionID: UUID = UUID(),
    categoryID: UUID = UUID(),
    startDate: Date,
    endDate: Date? = nil,
    plannedMinutes: Int = 25,
    isStopwatch: Bool = false,
    isManual: Bool = false,
    status: SessionStatus = .completed,
    stopReason: StopReason? = nil,
    completedDate: Date? = nil,
    elapsedSeconds: Int = 0
) -> FocusSession {
    FocusSession(
        sessionID: sessionID,
        categoryID: categoryID,
        startDate: startDate,
        endDate: endDate,
        plannedMinutes: plannedMinutes,
        isStopwatch: isStopwatch,
        isManual: isManual,
        status: status,
        stopReason: stopReason,
        completedDate: completedDate,
        elapsedSeconds: elapsedSeconds
    )
}
