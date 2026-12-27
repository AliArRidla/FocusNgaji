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
    // `FocusNgaji.Category` is qualified to avoid a clash with the ObjC runtime's `Category`.
    return try ModelContainer(for: FocusNgaji.Category.self, FocusSession.self, configurations: configuration)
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
