//
//  SettingsPage.swift
//  FocusNgaji
//
//  Settings page, revealed by swiping right from Home (#20, H-05, H-06,
//  H-07). Restyled to follow the owner's FocusPomo Settings references 1:1
//  in structure and style — "Welcome ^_^" header with the quote, muted
//  section headers, grouped `groupFill` cards, the same row anatomy — with
//  FocusNgaji's own features only (hybrid scope chosen by the owner):
//
//  - Pomodoro Technique: Focus Duration (the selected category's duration,
//    the same value the Home duration picker edits, H-04), Pomodoro Cycle,
//    Short Break, Long Break (S-03), with the reference descriptions.
//  - Categories: opens `CategoriesView` for add, rename, recolor, archive,
//    unarchive, delete, and per-category duration (S-02, H-07).
//  - Tomatoes Setting: pile range Today / This week / This month (H-02).
//  - App Blocker: non-interactive placeholder for #24 (M4-3, F-01).
//  - About: app name, tagline, and version from the bundle.
//
//  The reference's paywall banner, `PLUS`/`NEW` badges, and rows with no
//  FocusNgaji feature behind them (Get Support, notifications, sync, date &
//  time, language, Apple Health, rating/share) are intentionally omitted.
//  Values persist in `UserDefaults` through the same `focusngaji.` keys as
//  `AppSettings`, read with `@AppStorage` so Home and Settings stay in sync
//  live. Surfaces are solid fills on the flat `canvas` (V-08, V-10 revised).
//

import SwiftData
import SwiftUI

struct SettingsPage: View {
    let onBack: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]

    @AppStorage(AppSettings.Key.shortBreakMinutes)
    private var shortBreakMinutes = AppSettings.Defaults.shortBreakMinutes
    @AppStorage(AppSettings.Key.longBreakMinutes)
    private var longBreakMinutes = AppSettings.Defaults.longBreakMinutes
    @AppStorage(AppSettings.Key.longBreakInterval)
    private var longBreakInterval = AppSettings.Defaults.longBreakInterval
    @AppStorage(AppSettings.Key.pileRange)
    private var pileRangeRaw = AppSettings.Defaults.pileRange.rawValue
    @AppStorage(AppSettings.Key.selectedCategoryID)
    private var selectedCategoryIDRaw = ""

    @State private var activeSheet: SettingsSheet?
    @State private var showCategories = false

    // MARK: - Derived state

    private var activeCategories: [FocusCategory] {
        categories.filter { !$0.isArchived }
    }

    /// The category whose focus duration the Focus Duration row edits: the
    /// last one picked on Home (`focusngaji.selectedCategoryID`), falling back
    /// to the first active category in sort order — the same rule Home uses.
    private var selectedCategory: FocusCategory? {
        if let id = UUID(uuidString: selectedCategoryIDRaw),
           let match = categories.first(where: { $0.id == id && !$0.isArchived }) {
            return match
        }
        return activeCategories.first
    }

    private var pileRange: PileRange {
        PileRange(rawValue: pileRangeRaw) ?? AppSettings.Defaults.pileRange
    }

    private var versionLabel: String {
        let info = Bundle.main.infoDictionary
        return SettingsFormatting.versionLabel(
            version: info?["CFBundleShortVersionString"] as? String,
            build: info?["CFBundleVersion"] as? String
        )
    }

    // MARK: - Body

    var body: some View {
        PagerPageScaffold(
            title: SettingsFormatting.welcomeTitle,
            subtitle: SettingsFormatting.welcomeQuote,
            onBack: onBack
        ) {
            VStack(alignment: .leading, spacing: 26) {
                pomodoroSection
                categoriesSection
                tomatoesSection
                appBlockerSection
                aboutSection
            }
        }
        .accessibilityAction(.escape, onBack)
        .sheet(item: $activeSheet) { sheet in
            optionSheet(for: sheet)
        }
        .fullScreenCover(isPresented: $showCategories) {
            CategoriesView()
        }
    }

    // MARK: - Pomodoro Technique

    private var pomodoroSection: some View {
        SettingsSection(SettingsFormatting.pomodoroSectionTitle) {
            focusDurationRow
            SettingsLinkRow(
                SettingsFormatting.cycleTitle,
                subtitle: SettingsFormatting.cycleDescription,
                value: SettingsFormatting.cycleLabel(effectiveLongBreakInterval)
            ) {
                activeSheet = .longBreakInterval
            }
            SettingsLinkRow(
                SettingsFormatting.shortBreakTitle,
                subtitle: SettingsFormatting.shortBreakDescription,
                value: SettingsFormatting.minutesLabel(effectiveShortBreakMinutes)
            ) {
                activeSheet = .shortBreak
            }
            SettingsLinkRow(
                SettingsFormatting.longBreakTitle,
                subtitle: SettingsFormatting.longBreakDescription,
                value: SettingsFormatting.minutesLabel(effectiveLongBreakMinutes)
            ) {
                activeSheet = .longBreak
            }
        }
    }

    private var focusDurationRow: some View {
        SettingsLinkRow(
            SettingsFormatting.focusDurationTitle,
            subtitle: focusDurationSubtitle,
            value: focusDurationValue,
            showsChevron: selectedCategory != nil
        ) {
            guard selectedCategory != nil else { return }
            activeSheet = .focusDuration
        }
        .disabled(selectedCategory == nil)
    }

    private var focusDurationSubtitle: String {
        if let category = selectedCategory {
            return SettingsFormatting.focusDurationSubtitle(categoryName: category.name)
        }
        return SettingsFormatting.focusDurationEmptySubtitle
    }

    private var focusDurationValue: String {
        guard let category = selectedCategory else {
            return SettingsFormatting.noValueLabel
        }
        return SettingsFormatting.focusDurationLabel(category.focusMinutes)
    }

    // MARK: - Categories

    private var categoriesSection: some View {
        SettingsSection(SettingsFormatting.categoriesSectionTitle) {
            SettingsLinkRow(
                SettingsFormatting.manageCategoriesTitle,
                subtitle: SettingsFormatting.manageCategoriesSubtitle,
                value: SettingsFormatting.categoryCountLabel(active: activeCategories.count)
            ) {
                showCategories = true
            }
        }
    }

    // MARK: - Tomatoes Setting

    private var tomatoesSection: some View {
        SettingsSection(SettingsFormatting.tomatoesSectionTitle) {
            SettingsLinkRow(
                SettingsFormatting.pileRangeTitle,
                subtitle: SettingsFormatting.pileRangeSubtitle,
                value: SettingsFormatting.pileRangeRowTitle(pileRange)
            ) {
                activeSheet = .pileRange
            }
        }
    }

    // MARK: - App Blocker

    private var appBlockerSection: some View {
        SettingsSection(SettingsFormatting.appBlockerSectionTitle) {
            SettingsRow(
                SettingsFormatting.appBlockerTitle,
                subtitle: SettingsFormatting.appBlockerSubtitle
            ) {
                SettingsValueLabel(SettingsFormatting.comingSoonLabel)
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        SettingsSection(SettingsFormatting.aboutSectionTitle) {
            SettingsRow(
                SettingsFormatting.appNameTitle,
                subtitle: SettingsFormatting.appTagline
            )
            .accessibilityElement(children: .combine)

            SettingsRow(SettingsFormatting.versionTitle) {
                SettingsValueLabel(versionLabel)
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Wheel sheets

    private enum SettingsSheet: String, Identifiable {
        case focusDuration
        case shortBreak
        case longBreak
        case longBreakInterval
        case pileRange

        var id: String { rawValue }
    }

    private var effectiveShortBreakMinutes: Int {
        SettingsFormatting.nearest(shortBreakMinutes, in: SettingsFormatting.shortBreakOptions)
    }

    private var effectiveLongBreakMinutes: Int {
        SettingsFormatting.nearest(longBreakMinutes, in: SettingsFormatting.longBreakOptions)
    }

    private var effectiveLongBreakInterval: Int {
        SettingsFormatting.nearest(longBreakInterval, in: SettingsFormatting.cycleOptions)
    }

    private var shortBreakSelection: Binding<Int> {
        Binding(
            get: { effectiveShortBreakMinutes },
            set: { shortBreakMinutes = $0 }
        )
    }

    private var longBreakSelection: Binding<Int> {
        Binding(
            get: { effectiveLongBreakMinutes },
            set: { longBreakMinutes = $0 }
        )
    }

    private var longBreakIntervalSelection: Binding<Int> {
        Binding(
            get: { effectiveLongBreakInterval },
            set: { longBreakInterval = $0 }
        )
    }

    private var pileRangeSelection: Binding<PileRange> {
        Binding(
            get: { pileRange },
            set: { pileRangeRaw = $0.rawValue }
        )
    }

    /// Writes the wheel's value to the selected category's duration, the same
    /// field the Home duration ruler edits (H-04).
    private var focusDurationSelection: Binding<Int> {
        Binding(
            get: {
                SettingsFormatting.focusPickerValue(
                    selectedCategory?.focusMinutes ?? AppSettings.Defaults.focusMinutes
                )
            },
            set: { newValue in
                guard let category = selectedCategory else { return }
                category.focusMinutes = newValue
                try? modelContext.save()
            }
        )
    }

    @ViewBuilder
    private func optionSheet(for sheet: SettingsSheet) -> some View {
        switch sheet {
        case .focusDuration:
            SettingsOptionSheet(
                title: SettingsFormatting.focusDurationTitle,
                options: SettingsFormatting.focusOptions,
                selection: focusDurationSelection,
                label: SettingsFormatting.minutesLabel
            )
        case .shortBreak:
            SettingsOptionSheet(
                title: SettingsFormatting.shortBreakTitle,
                options: SettingsFormatting.shortBreakOptions,
                selection: shortBreakSelection,
                label: SettingsFormatting.minutesLabel
            )
        case .longBreak:
            SettingsOptionSheet(
                title: SettingsFormatting.longBreakTitle,
                options: SettingsFormatting.longBreakOptions,
                selection: longBreakSelection,
                label: SettingsFormatting.minutesLabel
            )
        case .longBreakInterval:
            SettingsOptionSheet(
                title: SettingsFormatting.cycleTitle,
                options: SettingsFormatting.cycleOptions,
                selection: longBreakIntervalSelection,
                label: SettingsFormatting.cycleLabel
            )
        case .pileRange:
            SettingsOptionSheet(
                title: SettingsFormatting.pileRangeTitle,
                options: SettingsFormatting.pileRangeOptions,
                selection: pileRangeSelection,
                label: SettingsFormatting.pileRangeRowTitle
            )
        }
    }
}

#if DEBUG
#Preview("Settings — light") {
    SettingsPage(onBack: {})
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Settings — dark") {
    SettingsPage(onBack: {})
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.dark)
}
#endif
