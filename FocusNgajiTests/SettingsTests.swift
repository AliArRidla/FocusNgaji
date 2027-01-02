//
//  SettingsTests.swift
//  FocusNgajiTests
//
//  Covers the Settings page rules (#20, H-02, H-07, S-02, S-03): option lists,
//  nearest-option clamping for stored out-of-range values, reference-style
//  labels ("25min", "Today"), bundle version formatting, category name
//  validation, next sort order, and the persistence behaviour behind safe
//  category deletion (sessions keep their category id).
//

import Foundation
import SwiftData
import Testing
@testable import FocusNgaji

struct SettingsFormattingTests {

    // MARK: - Options

    @Test func optionListsMatchDecisionLog() {
        #expect(SettingsFormatting.focusOptions.first == 5)
        #expect(SettingsFormatting.focusOptions.last == 180)
        #expect(SettingsFormatting.focusOptions.count == 36)
        #expect(SettingsFormatting.focusOptions.allSatisfy { $0 % 5 == 0 })

        #expect(SettingsFormatting.shortBreakOptions == Array(1...30))
        #expect(SettingsFormatting.longBreakOptions.first == 5)
        #expect(SettingsFormatting.longBreakOptions.last == 60)
        #expect(SettingsFormatting.longBreakOptions.allSatisfy { $0 % 5 == 0 })
        #expect(SettingsFormatting.cycleOptions == Array(1...12))

        #expect(SettingsFormatting.pileRangeOptions == [.today, .week, .month])
    }

    @Test func nearestPicksTheClosestOptionAndClampsOutOfRangeValues() {
        #expect(SettingsFormatting.nearest(0, in: SettingsFormatting.focusOptions) == 5)
        #expect(SettingsFormatting.nearest(3, in: SettingsFormatting.focusOptions) == 5)
        #expect(SettingsFormatting.nearest(7, in: SettingsFormatting.focusOptions) == 5)
        #expect(SettingsFormatting.nearest(8, in: SettingsFormatting.focusOptions) == 10)
        #expect(SettingsFormatting.nearest(22, in: SettingsFormatting.focusOptions) == 20)
        #expect(SettingsFormatting.nearest(999, in: SettingsFormatting.focusOptions) == 180)
        #expect(SettingsFormatting.nearest(-10, in: SettingsFormatting.focusOptions) == 5)

        #expect(SettingsFormatting.nearest(0, in: SettingsFormatting.shortBreakOptions) == 1)
        #expect(SettingsFormatting.nearest(17, in: SettingsFormatting.shortBreakOptions) == 17)
        #expect(SettingsFormatting.nearest(99, in: SettingsFormatting.shortBreakOptions) == 30)

        #expect(SettingsFormatting.nearest(7, in: SettingsFormatting.longBreakOptions) == 5)
        #expect(SettingsFormatting.nearest(8, in: SettingsFormatting.longBreakOptions) == 10)
        #expect(SettingsFormatting.nearest(999, in: SettingsFormatting.longBreakOptions) == 60)

        #expect(SettingsFormatting.nearest(0, in: SettingsFormatting.cycleOptions) == 1)
        #expect(SettingsFormatting.nearest(40, in: SettingsFormatting.cycleOptions) == 12)
    }

    @Test func nearestBreaksTiesTowardsTheEarlierOptionAndHandlesEmptyLists() {
        #expect(SettingsFormatting.nearest(2, in: [1, 3]) == 1)
        #expect(SettingsFormatting.nearest(5, in: []) == 5)
    }

    // MARK: - Labels

    @Test func valueLabelsUseTheReferenceMinuteStyle() {
        #expect(SettingsFormatting.minutesLabel(25) == "25min")
        #expect(SettingsFormatting.minutesLabel(5) == "5min")
        #expect(SettingsFormatting.minutesLabel(20) == "20min")
        #expect(SettingsFormatting.minutesLabel(180) == "180min")

        #expect(SettingsFormatting.cycleLabel(4) == "4")
        #expect(SettingsFormatting.cycleLabel(1) == "1")
    }

    @Test func focusDurationLabelKeepsStopwatchAndSnapsOtherValues() {
        #expect(SettingsFormatting.focusDurationLabel(0) == "Stopwatch")
        #expect(SettingsFormatting.focusDurationLabel(25) == "25min")
        #expect(SettingsFormatting.focusDurationLabel(7) == "5min")
        #expect(SettingsFormatting.focusDurationLabel(8) == "10min")
        #expect(SettingsFormatting.focusDurationLabel(999) == "180min")
        #expect(SettingsFormatting.focusDurationLabel(-5) == "5min")

        #expect(SettingsFormatting.focusPickerValue(0) == 5)
        #expect(SettingsFormatting.focusPickerValue(25) == 25)
        #expect(SettingsFormatting.focusPickerValue(7) == 5)
        #expect(SettingsFormatting.focusPickerValue(180) == 180)
    }

    @Test func normalizedFocusMinutesKeepsStopwatchAndSnapsOptions() {
        #expect(SettingsFormatting.normalizedFocusMinutes(0) == 0)
        #expect(SettingsFormatting.normalizedFocusMinutes(7) == 5)
        #expect(SettingsFormatting.normalizedFocusMinutes(25) == 25)
        #expect(SettingsFormatting.normalizedFocusMinutes(999) == 180)
    }

    @Test func pileRangeRowTitlesMatchReferenceCasing() {
        #expect(SettingsFormatting.pileRangeRowTitle(.today) == "Today")
        #expect(SettingsFormatting.pileRangeRowTitle(.week) == "This week")
        #expect(SettingsFormatting.pileRangeRowTitle(.month) == "This month")
    }

    @Test func categoryCountLabelPluralizes() {
        #expect(SettingsFormatting.categoryCountLabel(active: 0) == "0 categories")
        #expect(SettingsFormatting.categoryCountLabel(active: 1) == "1 category")
        #expect(SettingsFormatting.categoryCountLabel(active: 4) == "4 categories")
    }

    @Test func versionLabelCombinesShortVersionAndBuild() {
        #expect(SettingsFormatting.versionLabel(version: "1.0", build: "1") == "1.0 (1)")
        #expect(SettingsFormatting.versionLabel(version: " 1.0 ", build: " 1 ") == "1.0 (1)")
        #expect(SettingsFormatting.versionLabel(version: "2.3", build: nil) == "2.3")
        #expect(SettingsFormatting.versionLabel(version: "2.3", build: "") == "2.3")
        #expect(SettingsFormatting.versionLabel(version: nil, build: "7") == "7")
        #expect(SettingsFormatting.versionLabel(version: "", build: "7") == "7")
        #expect(SettingsFormatting.versionLabel(version: nil, build: nil) == SettingsFormatting.noValueLabel)
        #expect(SettingsFormatting.versionLabel(version: "", build: "  ") == SettingsFormatting.noValueLabel)
    }

    @Test func referenceCopyMatchesTheOwnerScreenshots() {
        #expect(SettingsFormatting.welcomeTitle == "Welcome ^_^")
        #expect(SettingsFormatting.welcomeQuote == "What I do today is important because I am exchanging a day of my life for it.")
        #expect(SettingsFormatting.pomodoroSectionTitle == "Pomodoro Technique")
        #expect(SettingsFormatting.cycleTitle == "Pomodoro Cycle")
        #expect(SettingsFormatting.cycleDescription.hasPrefix("Typically, every 4 Pomodoros make up a cycle"))
        #expect(SettingsFormatting.shortBreakTitle == "Short Break")
        #expect(SettingsFormatting.longBreakTitle == "Long Break")
        #expect(SettingsFormatting.tomatoesSectionTitle == "Tomatoes Setting")
        #expect(SettingsFormatting.focusDurationSubtitle(categoryName: "Tilawah") == "Used for Tilawah on Home.")
    }

    // MARK: - Category validation

    @Test func trimmedCategoryNameRemovesSurroundingWhitespace() {
        #expect(SettingsFormatting.trimmedCategoryName("  Tilawah \n") == "Tilawah")
        #expect(SettingsFormatting.trimmedCategoryName("   \t ") == "")
    }

    @Test func categoryNameRejectsEmptyOrWhitespaceOnlyNames() {
        #expect(SettingsFormatting.categoryNameError("", existingNames: []) == SettingsFormatting.categoryNameEmptyMessage)
        #expect(SettingsFormatting.categoryNameError("   \n", existingNames: ["Tilawah"]) == SettingsFormatting.categoryNameEmptyMessage)
    }

    @Test func categoryNameAcceptsUpToTwentyFourCharactersAfterTrimming() {
        let maxName = String(repeating: "a", count: SettingsFormatting.categoryNameMaxLength)
        let tooLong = String(repeating: "a", count: SettingsFormatting.categoryNameMaxLength + 1)

        #expect(SettingsFormatting.categoryNameError(maxName, existingNames: []) == nil)
        #expect(SettingsFormatting.categoryNameError("  \(maxName)  ", existingNames: ["Tilawah"]) == nil)
        #expect(SettingsFormatting.categoryNameError(tooLong, existingNames: []) == SettingsFormatting.categoryNameTooLongMessage())
        #expect(SettingsFormatting.categoryNameError(" \(tooLong) ", existingNames: []) == SettingsFormatting.categoryNameTooLongMessage())
    }

    @Test func categoryNameRejectsDuplicatesIgnoringCaseAndWhitespace() {
        let existing = ["Tilawah", "Hafalan", "Murajaah", "Tafsir"]

        #expect(SettingsFormatting.categoryNameError("tilawah", existingNames: existing) == SettingsFormatting.categoryNameDuplicateMessage)
        #expect(SettingsFormatting.categoryNameError("  TILAWAH ", existingNames: existing) == SettingsFormatting.categoryNameDuplicateMessage)
        #expect(SettingsFormatting.categoryNameError("Tilawah", existingNames: [" Tilawah "]) == SettingsFormatting.categoryNameDuplicateMessage)
        #expect(SettingsFormatting.categoryNameError("Doa", existingNames: existing) == nil)
    }

    @Test func nextSortOrderAppendsAfterTheHighestExistingOrder() {
        #expect(SettingsFormatting.nextSortOrder(existing: []) == 0)
        #expect(SettingsFormatting.nextSortOrder(existing: [0, 1, 2, 3]) == 4)
        #expect(SettingsFormatting.nextSortOrder(existing: [5, 2]) == 6)
        #expect(SettingsFormatting.nextSortOrder(existing: [0]) == 1)
    }
}

struct SettingsCategoryStoreTests {

    @Test func newCategoryAppendsAfterTheSeededCategories() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try DefaultCategories.seedIfNeeded(in: context, settings: AppSettings(defaults: defaults))

        let seeded = try context.fetch(FetchDescriptor<FocusCategory>())
        let sortOrder = SettingsFormatting.nextSortOrder(existing: seeded.map(\.sortOrder))
        #expect(sortOrder == 4)

        context.insert(
            FocusCategory(
                name: "Doa",
                colorHex: "#7C9A6E",
                focusMinutes: 40,
                sortOrder: sortOrder
            )
        )
        try context.save()

        let stored = try context.fetch(
            FetchDescriptor<FocusCategory>(sortBy: [SortDescriptor(\.sortOrder)])
        )
        #expect(stored.map(\.name) == ["Tilawah", "Hafalan", "Murajaah", "Tafsir", "Doa"])
        #expect(stored.last?.focusMinutes == 40)
    }

    @Test func archivingKeepsTheCategoryAndItsColourForHistory() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let tilawah = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0)
        context.insert(tilawah)
        try context.save()

        tilawah.isArchived = true
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<FocusCategory>()).first)
        #expect(stored.isArchived == true)
        #expect(stored.name == "Tilawah")
        #expect(stored.colorHex == "#EE7D2B")
    }

    @Test func deletingACategoryKeepsItsSessions() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let tilawah = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0)
        let session = FocusSession(categoryID: tilawah.id, plannedMinutes: 25)
        context.insert(tilawah)
        context.insert(session)
        try context.save()

        let categoryID = tilawah.id
        context.delete(tilawah)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<FocusCategory>()) == 0)
        let sessions = try context.fetch(FetchDescriptor<FocusSession>())
        #expect(sessions.count == 1)
        #expect(sessions.first?.categoryID == categoryID)
    }
}
