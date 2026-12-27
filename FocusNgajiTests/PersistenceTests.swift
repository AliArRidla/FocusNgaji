//
//  PersistenceTests.swift
//  FocusNgajiTests
//
//  Covers the SwiftData models (ARCHITECTURE.md §3), the typed enum accessors,
//  and the one-time seeding of the four built-in categories (S-02, V-03).
//
//  `FocusNgaji.Category` is qualified because the Objective-C runtime also
//  exports a `Category` type into every file that imports Foundation.
//

import Foundation
import SwiftData
import Testing
import UIKit
@testable import FocusNgaji

// MARK: - Category

struct CategoryModelTests {

    @Test func initializerDefaultsMatchArchitecture() {
        let category = FocusNgaji.Category(name: "Tilawah")

        #expect(category.focusMinutes == 25)
        #expect(category.isArchived == false)
        #expect(category.sortOrder == 0)
        #expect(category.colorHex == "#EE7D2B")
        #expect(category.systemImage == "book")
    }

    @Test func eachCategoryGetsItsOwnIdentity() {
        let first = FocusNgaji.Category(name: "Tilawah")
        let second = FocusNgaji.Category(name: "Hafalan")

        #expect(first.id != second.id)
    }

    @Test func roundTripsAllFieldsThroughTheStore() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let id = UUID()

        context.insert(
            FocusNgaji.Category(
                id: id,
                name: "Tafsir",
                colorHex: "#C9A45C",
                systemImage: "lightbulb",
                focusMinutes: 40,
                sortOrder: 7,
                isArchived: true
            )
        )
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<FocusNgaji.Category>()).first { $0.id == id })
        #expect(stored.name == "Tafsir")
        #expect(stored.colorHex == "#C9A45C")
        #expect(stored.systemImage == "lightbulb")
        #expect(stored.focusMinutes == 40)
        #expect(stored.sortOrder == 7)
        #expect(stored.isArchived == true)
    }
}

// MARK: - FocusSession

struct FocusSessionModelTests {

    @Test func initializerDefaultsMatchArchitecture() {
        let categoryID = UUID()
        let session = FocusSession(categoryID: categoryID)

        #expect(session.categoryID == categoryID)
        #expect(session.endDate == nil)
        #expect(session.plannedMinutes == 25)
        #expect(session.isStopwatch == false)
        #expect(session.isManual == false)
        #expect(session.status == .running)
        #expect(session.statusRaw == "running")
        #expect(session.stopReason == nil)
        #expect(session.stopReasonRaw == nil)
        #expect(session.completedDate == nil)
        #expect(session.elapsedSeconds == 0)
        #expect(session.tomatoSpawned == false)
        #expect(session.pausedRemainingSeconds == nil)
    }

    @Test func eachSessionGetsItsOwnAlarmID() {
        let first = FocusSession(categoryID: UUID())
        let second = FocusSession(categoryID: UUID())

        #expect(first.sessionID != second.sessionID)
    }

    @Test func roundTripsCompletedSessionThroughTheStore() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let sessionID = UUID()
        let categoryID = UUID()
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let end = start.addingTimeInterval(25 * 60)
        let completed = end.addingTimeInterval(3)

        context.insert(
            FocusSession(
                sessionID: sessionID,
                categoryID: categoryID,
                startDate: start,
                endDate: end,
                plannedMinutes: 25,
                status: .completed,
                stopReason: .timeUp,
                completedDate: completed,
                elapsedSeconds: 1500,
                tomatoSpawned: true
            )
        )
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<FocusSession>()).first { $0.sessionID == sessionID })
        #expect(stored.categoryID == categoryID)
        #expect(stored.startDate == start)
        #expect(stored.endDate == end)
        #expect(stored.plannedMinutes == 25)
        #expect(stored.isStopwatch == false)
        #expect(stored.isManual == false)
        #expect(stored.statusRaw == "completed")
        #expect(stored.status == .completed)
        #expect(stored.stopReasonRaw == "timeUp")
        #expect(stored.stopReason == .timeUp)
        #expect(stored.completedDate == completed)
        #expect(stored.elapsedSeconds == 1500)
        #expect(stored.tomatoSpawned == true)
        #expect(stored.pausedRemainingSeconds == nil)
    }

    @Test func roundTripsPausedStopwatchSessionThroughTheStore() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let sessionID = UUID()

        context.insert(
            FocusSession(
                sessionID: sessionID,
                categoryID: UUID(),
                plannedMinutes: 0,
                isStopwatch: true,
                pausedRemainingSeconds: 420
            )
        )
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<FocusSession>()).first { $0.sessionID == sessionID })
        #expect(stored.plannedMinutes == 0)
        #expect(stored.isStopwatch == true)
        #expect(stored.endDate == nil)
        #expect(stored.pausedRemainingSeconds == 420)
        #expect(stored.status == .running)
    }

    @Test func manualEntryRoundTripsAsAlreadyCompleted() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let sessionID = UUID()
        let loggedAt = Date(timeIntervalSince1970: 1_790_100_000)

        context.insert(
            FocusSession(
                sessionID: sessionID,
                categoryID: UUID(),
                startDate: loggedAt.addingTimeInterval(-40 * 60),
                plannedMinutes: 40,
                isManual: true,
                status: .completed,
                stopReason: .timeUp,
                completedDate: loggedAt,
                elapsedSeconds: 2400
            )
        )
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<FocusSession>()).first { $0.sessionID == sessionID })
        #expect(stored.isManual == true)
        #expect(stored.plannedMinutes == 40)
        #expect(stored.status == .completed)
        #expect(stored.completedDate == loggedAt)
        #expect(stored.elapsedSeconds == 2400)
    }

    @Test func typedStatusAndStopReasonAccessorsDriveRawValues() {
        let session = FocusSession(categoryID: UUID())

        session.status = .stopped
        #expect(session.statusRaw == "stopped")
        #expect(session.status == .stopped)

        session.stopReason = .userStopped
        #expect(session.stopReasonRaw == "userStopped")
        #expect(session.stopReason == .userStopped)

        session.stopReason = nil
        #expect(session.stopReasonRaw == nil)
        #expect(session.stopReason == nil)
    }

    @Test func unknownRawValuesFallBackInsteadOfCrashing() {
        let session = FocusSession(categoryID: UUID())

        session.statusRaw = "paused"
        session.stopReasonRaw = "cancelled"

        #expect(session.status == .running)
        #expect(session.stopReason == nil)
    }

    @Test func enumRawValuesMatchArchitectureStorageContract() {
        #expect(SessionStatus.allCases.map(\.rawValue) == ["running", "completed", "stopped", "interrupted"])
        #expect(StopReason.allCases.map(\.rawValue) == ["timeUp", "userStopped", "interrupted"])
    }
}

// MARK: - DefaultCategories seeding

struct DefaultCategoriesSeedingTests {

    @Test func seedMatchesDecisionLog() {
        #expect(DefaultCategories.all.map(\.name) == ["Tilawah", "Hafalan", "Murajaah", "Tafsir"])
        #expect(DefaultCategories.all.map(\.colorHex) == ["#EE7D2B", "#7C9A6E", "#6F7FB0", "#C9A45C"])
    }

    @Test func seedColoursMatchDesignPalette() {
        #expect(DefaultCategories.all.map(\.colorHex) == [
            Palette.Category.tilawah.hexString,
            Palette.Category.hafalan.hexString,
            Palette.Category.murajaah.hexString,
            Palette.Category.tafsir.hexString,
        ])
    }

    @Test func seedSymbolsExistInTheSystemCatalog() {
        for seed in DefaultCategories.all {
            #expect(
                UIImage(systemName: seed.systemImage) != nil,
                "\(seed.name) uses unknown SF Symbol \(seed.systemImage)"
            )
        }
    }

    @Test func firstLaunchSeedsFourCategoriesAndSetsFlag() throws {
        let container = try makeInMemoryContainer()
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        let inserted = try DefaultCategories.seedIfNeeded(in: container.mainContext, settings: settings)

        #expect(inserted == 4)
        #expect(settings.didSeedCategories == true)

        let stored = try container.mainContext.fetch(
            FetchDescriptor<FocusNgaji.Category>(sortBy: [SortDescriptor(\.sortOrder)])
        )
        #expect(stored.count == 4)
        #expect(stored.map(\.name) == ["Tilawah", "Hafalan", "Murajaah", "Tafsir"])
        #expect(stored.map(\.colorHex) == DefaultCategories.all.map(\.colorHex))
        #expect(stored.map(\.systemImage) == DefaultCategories.all.map(\.systemImage))
        #expect(stored.map(\.sortOrder) == [0, 1, 2, 3])
        #expect(stored.allSatisfy { $0.focusMinutes == 25 })
        #expect(stored.allSatisfy { $0.isArchived == false })
    }

    @Test func seedingTwiceIsIdempotent() throws {
        let container = try makeInMemoryContainer()
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        let firstInserted = try DefaultCategories.seedIfNeeded(in: container.mainContext, settings: settings)
        let idsAfterFirstRun = try container.mainContext.fetch(FetchDescriptor<FocusNgaji.Category>()).map(\.id).sorted { $0.uuidString < $1.uuidString }

        let secondInserted = try DefaultCategories.seedIfNeeded(in: container.mainContext, settings: settings)
        let idsAfterSecondRun = try container.mainContext.fetch(FetchDescriptor<FocusNgaji.Category>()).map(\.id).sorted { $0.uuidString < $1.uuidString }

        #expect(firstInserted == 4)
        #expect(secondInserted == 0)
        #expect(idsAfterSecondRun == idsAfterFirstRun)
        #expect(idsAfterSecondRun.count == 4)
    }

    @Test func skipsSeedingWhenFlagIsAlreadySet() throws {
        let container = try makeInMemoryContainer()
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)
        settings.didSeedCategories = true

        let inserted = try DefaultCategories.seedIfNeeded(in: container.mainContext, settings: settings)

        #expect(inserted == 0)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<FocusNgaji.Category>()) == 0)
        #expect(settings.didSeedCategories == true)
    }

    @Test func deletingEveryCategoryDoesNotReseedThem() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        try DefaultCategories.seedIfNeeded(in: context, settings: settings)
        for category in try context.fetch(FetchDescriptor<FocusNgaji.Category>()) {
            context.delete(category)
        }
        try context.save()

        let inserted = try DefaultCategories.seedIfNeeded(in: context, settings: settings)

        #expect(inserted == 0)
        #expect(try context.fetchCount(FetchDescriptor<FocusNgaji.Category>()) == 0)
    }

    @Test func restoresFlagWithoutDuplicatingWhenStoreAlreadyHasCategories() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: defaults)

        context.insert(FocusNgaji.Category(name: "Custom", colorHex: "#123456", systemImage: "star", sortOrder: 0))
        try context.save()

        let inserted = try DefaultCategories.seedIfNeeded(in: context, settings: settings)

        #expect(inserted == 0)
        #expect(settings.didSeedCategories == true)
        #expect(try context.fetch(FetchDescriptor<FocusNgaji.Category>()).map(\.name) == ["Custom"])
    }
}
