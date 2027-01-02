//
//  SettingsFormatting.swift
//  FocusNgaji
//
//  Pure copy, option lists, labels, and validation for the Settings page
//  (#20, DECISIONS.md H-02, H-07, S-02, S-03, V-03). The page follows the
//  owner's FocusPomo Settings references 1:1 in structure and style (welcome
//  header and quote, grouped cards, row anatomy) with FocusNgaji's own
//  features only: no paywall banner, no `PLUS`/`NEW` badges, and none of the
//  reference rows that have no FocusNgaji feature behind them. Foundation
//  only so every rule can be unit-tested without a view (ARCHITECTURE.md §10).
//

import Foundation

enum SettingsFormatting {

    // MARK: - Header

    static let welcomeTitle = "Welcome ^_^"
    static let welcomeQuote = "What I do today is important because I am exchanging a day of my life for it."

    // MARK: - Pomodoro Technique

    static let pomodoroSectionTitle = "Pomodoro Technique"
    static let focusDurationTitle = "Focus Duration"
    static let focusDurationStopwatchLabel = "Stopwatch"

    /// Row subtitle for Focus Duration while an active category is selected.
    static func focusDurationSubtitle(categoryName: String) -> String {
        "Used for \(categoryName) on Home."
    }

    /// Row subtitle for Focus Duration when every category is archived or deleted.
    static let focusDurationEmptySubtitle = "Add a category to set a focus duration."

    static let cycleTitle = "Pomodoro Cycle"
    static let cycleDescription = "Typically, every 4 Pomodoros make up a cycle, which helps us get into a deep focus mode. Using the Pomodoro Technique, it's easier to concentrate."

    static let shortBreakTitle = "Short Break"
    static let shortBreakDescription = "After each Pomodoro, you can take a short break. It helps refresh your mind for the next Pomodoro and boosts creativity."

    static let longBreakTitle = "Long Break"
    static let longBreakDescription = "After each Pomodoro cycle, you can take a longer break. This helps restore your energy. Balancing effort and rest is the key to maintaining long-term productivity."

    // MARK: - Categories

    static let categoriesSectionTitle = "Categories"
    static let manageCategoriesTitle = "Manage Categories"
    static let manageCategoriesSubtitle = "Add, rename, recolor, archive, or delete."

    static let categoriesPageTitle = "Categories"
    static let categoriesPageSubtitle = "Add, rename, recolor, archive, or delete categories."
    static let addCategoryTitle = "Add Category"
    static let archivedSectionTitle = "Archived"
    static let archivedNote = "Archived categories are hidden on Home and in new entries. Their sessions stay in your calendar and summary."
    static let emptyCategoriesTitle = "No categories yet"
    static let emptyCategoriesMessage = "Add a category to start tracking your focus."
    static let emptyActiveCategoriesTitle = "No active categories"
    static let emptyActiveCategoriesMessage = "Add a category or unarchive one below."
    static let archivedRowSubtitle = "Hidden from Home and new entries."

    /// Value shown on the Manage Categories row (active categories only).
    static func categoryCountLabel(active count: Int) -> String {
        count == 1 ? "1 category" : "\(count) categories"
    }

    // MARK: - Category editor

    static let newCategoryTitle = "New Category"
    static let editCategoryTitle = "Edit Category"
    static let newCategorySubtitle = "Choose a name, colour, and focus duration."
    static let editCategorySubtitle = "Rename, recolor, archive, or delete this category."
    static let nameSectionTitle = "Name"
    static let nameFieldPlaceholder = "Category name"
    static let colourSectionTitle = "Colour"
    static let customColourTitle = "Custom Colour"
    static let customColourSubtitle = "Pick any colour you like."
    static let durationSectionTitle = "Duration"
    static let editorFocusDurationSubtitle = "Used when this category is selected on Home."
    static let saveNewCategoryTitle = "Save Category"
    static let saveChangesTitle = "Save Changes"
    static let archiveCategoryTitle = "Archive Category"
    static let unarchiveCategoryTitle = "Unarchive Category"
    static let deleteCategoryTitle = "Delete Category"
    static let saveCategoryErrorMessage = "Couldn't save this category. Please try again."

    /// Maximum length of a category name after trimming.
    static let categoryNameMaxLength = 24

    static let categoryNameEmptyMessage = "Enter a category name."
    static let categoryNameDuplicateMessage = "A category with this name already exists."

    static func categoryNameTooLongMessage() -> String {
        "Keep the name to \(categoryNameMaxLength) characters or fewer."
    }

    /// Deletes the category only after confirmation; sessions keep their id and
    /// show up as "Uncategorised" in the summary.
    static func deleteConfirmationTitle(categoryName: String) -> String {
        "Delete “\(categoryName)”?"
    }

    static let deleteConfirmationMessage = "Its sessions stay in your calendar and summary as Uncategorised. This can't be undone."
    static let cancelTitle = "Cancel"

    // MARK: - Tomatoes Setting

    static let tomatoesSectionTitle = "Tomatoes Setting"
    static let pileRangeTitle = "Display Tomatoes"
    static let pileRangeSubtitle = "Choose how much history the tomato pile on Home shows."

    static func pileRangeRowTitle(_ range: PileRange) -> String {
        switch range {
        case .today: return "Today"
        case .week: return "This week"
        case .month: return "This month"
        }
    }

    // MARK: - App Blocker

    static let appBlockerSectionTitle = "App Blocker"
    static let appBlockerTitle = "App Blocker"
    static let appBlockerSubtitle = "Block the apps or categories you select."
    static let comingSoonLabel = "Coming soon"

    // MARK: - About

    static let aboutSectionTitle = "About"
    static let appNameTitle = "FocusNgaji"
    static let appTagline = "Focus on your recitation, one Pomodoro at a time."
    static let versionTitle = "Version"
    static let noValueLabel = "—"

    // MARK: - Option lists

    /// Focus duration: custom countdowns 5–180 minutes in 5-minute steps (S-04).
    /// Stopwatch (`0`) is a mode, not a duration, and stays on the Home ruler.
    static let focusOptions = Array(stride(from: 5, through: 180, by: 5))
    static let shortBreakOptions = Array(1...30)
    static let longBreakOptions = Array(stride(from: 5, through: 60, by: 5))
    static let cycleOptions = Array(1...12)
    static let pileRangeOptions: [PileRange] = PileRange.allCases

    // MARK: - Labels

    /// Reference-style minute value: "25min", "5min", "20min".
    static func minutesLabel(_ minutes: Int) -> String {
        "\(minutes)min"
    }

    /// Cycle count value: "4".
    static func cycleLabel(_ cycles: Int) -> String {
        "\(cycles)"
    }

    /// Row value for a category's focus duration. `0` is the stopwatch mode
    /// from the Home ruler; any other stored value snaps to the nearest
    /// 5-minute option so a legacy or malformed value never shows a label the
    /// picker cannot reproduce.
    static func focusDurationLabel(_ minutes: Int) -> String {
        minutes == 0 ? focusDurationStopwatchLabel : minutesLabel(focusPickerValue(minutes))
    }

    /// Selection shown in the focus-duration wheel for a stored value.
    static func focusPickerValue(_ minutes: Int) -> Int {
        nearest(minutes, in: focusOptions)
    }

    /// Value written back to `FocusCategory.focusMinutes` on save: keeps the
    /// stopwatch mode (`0`) untouched, otherwise snaps to a wheel option.
    static func normalizedFocusMinutes(_ minutes: Int) -> Int {
        minutes == 0 ? 0 : nearest(minutes, in: focusOptions)
    }

    /// Closest option in `options` to `value`. Ties go to the earlier (smaller)
    /// option, and an empty list returns `value` unchanged.
    static func nearest(_ value: Int, in options: [Int]) -> Int {
        guard let first = options.first else { return value }
        return options.dropFirst().reduce(first) { best, option in
            abs(option - value) < abs(best - value) ? option : best
        }
    }

    /// About row value: "1.0 (1)", or whichever part the bundle provides.
    static func versionLabel(version: String?, build: String?) -> String {
        let short = version?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let number = build?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch (short.isEmpty, number.isEmpty) {
        case (false, false):
            return "\(short) (\(number))"
        case (false, true):
            return short
        case (true, false):
            return number
        case (true, true):
            return noValueLabel
        }
    }

    // MARK: - Category validation

    static func trimmedCategoryName(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Returns the first validation problem for a category name, or `nil` when
    /// the trimmed name is usable: non-empty, at most `categoryNameMaxLength`
    /// characters, and not already used by another category (case-insensitive,
    /// compared after trimming). `existingNames` must exclude the category
    /// being edited so saving an unchanged name is allowed.
    static func categoryNameError(_ raw: String, existingNames: [String]) -> String? {
        let trimmed = trimmedCategoryName(raw)
        if trimmed.isEmpty {
            return categoryNameEmptyMessage
        }
        if trimmed.count > categoryNameMaxLength {
            return categoryNameTooLongMessage()
        }
        let isDuplicate = existingNames.contains { existing in
            trimmedCategoryName(existing).compare(trimmed, options: .caseInsensitive) == .orderedSame
        }
        return isDuplicate ? categoryNameDuplicateMessage : nil
    }

    /// Next `FocusCategory.sortOrder` after every existing category (including
    /// archived ones), so a new category lands at the end of the chip order
    /// and never reuses a deleted category's slot.
    static func nextSortOrder(existing: [Int]) -> Int {
        (existing.max() ?? -1) + 1
    }
}
