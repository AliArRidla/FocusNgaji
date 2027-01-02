//
//  ManualEntryView.swift
//  FocusNgaji
//
//  The "+" form on the weekly calendar (#18, DECISIONS.md T-06): category,
//  date & start time, and duration. Saving builds a completed session with
//  `ManualEntryFactory` and inserts it into SwiftData, so it counts for
//  statistics, the streak, and the tomato pile and shows up in the calendar
//  and Home pile at once. Validation follows `ManualEntryFactory.validationErrors`.
//

import SwiftData
import SwiftUI

struct ManualEntryView: View {
    let categories: [FocusCategory]
    let onSaved: (FocusSession) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategoryID: UUID?
    @State private var startDate: Date
    @State private var durationText: String
    @State private var attemptedSave = false
    @State private var saveError: String?
    @FocusState private var durationFocused: Bool

    /// - Parameters:
    ///   - categories: Selectable categories (archived ones are ignored).
    ///   - initialDate: Prefilled start time; defaults to now.
    ///   - onSaved: Called with the stored session after a successful save.
    init(
        categories: [FocusCategory],
        initialDate: Date = Date(),
        onSaved: @escaping (FocusSession) -> Void
    ) {
        self.categories = categories
        self.onSaved = onSaved

        let active = categories.filter { !$0.isArchived }
        let first = active.first
        let defaultMinutes = first?.focusMinutes ?? 0
        self._selectedCategoryID = State(initialValue: first?.id)
        self._startDate = State(initialValue: initialDate)
        self._durationText = State(initialValue: String(defaultMinutes > 0 ? defaultMinutes : 25))
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CircleIconButton(systemImage: "xmark", accessibilityLabel: "Close") {
                        dismiss()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Add entry")
                            .font(Typography.screenTitle)
                            .foregroundStyle(Palette.ink.color)
                            .accessibilityAddTraits(.isHeader)

                        Text("Log ngaji time that happened without the timer.")
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                    }

                    categoryCard
                    timeCard
                    durationCard

                    if let saveError {
                        errorText(saveError)
                    }

                    Button {
                        durationFocused = false
                        save()
                    } label: {
                        Label("Save entry", systemImage: "checkmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.primaryCapsule)
                    .accessibilityHint(Text("Saves this session to your calendar"))
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.canvas.color)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    durationFocused = false
                }
            }
        }
    }

    // MARK: - Cards

    private var categoryCard: some View {
        CardPanel {
            VStack(alignment: .leading, spacing: 12) {
                fieldLabel("Category")

                if categories.isEmpty {
                    Text("No categories available yet.")
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(categories) { category in
                                CategoryChip(
                                    name: category.name,
                                    color: Color(hex: category.colorHex) ?? Palette.tomato.color,
                                    isSelected: selectedCategoryID == category.id
                                ) {
                                    selectedCategoryID = category.id
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                if let categoryMessage {
                    errorText(categoryMessage)
                }
            }
        }
    }

    private var timeCard: some View {
        CardPanel {
            VStack(alignment: .leading, spacing: 12) {
                fieldLabel("Date & start time")

                VStack(spacing: 4) {
                    DatePicker(
                        "Date",
                        selection: $startDate,
                        in: ...Date(),
                        displayedComponents: .date
                    )
                    .font(Typography.body)
                    .foregroundStyle(Palette.ink.color)

                    DatePicker(
                        "Start time",
                        selection: $startDate,
                        displayedComponents: .hourAndMinute
                    )
                    .font(Typography.body)
                    .foregroundStyle(Palette.ink.color)
                }

                if let startMessage {
                    errorText(startMessage)
                }
            }
        }
    }

    private var durationCard: some View {
        CardPanel {
            VStack(alignment: .leading, spacing: 10) {
                fieldLabel("Duration")

                HStack(alignment: .center, spacing: 10) {
                    TextField("25", text: $durationText)
                        .keyboardType(.numberPad)
                        .focused($durationFocused)
                        .font(Typography.duration)
                        .foregroundStyle(Palette.ink.color)
                        .multilineTextAlignment(.center)
                        .frame(width: 96)
                        .padding(.vertical, 10)
                        .solidFill(
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous),
                            fill: Palette.pill.color
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    durationHasError ? Palette.tomato.color : Palette.line.color,
                                    lineWidth: 1
                                )
                        }
                        .accessibilityLabel(Text("Duration in minutes"))

                    Text("minutes")
                        .font(Typography.body)
                        .foregroundStyle(Palette.inkSoft.color)
                }

                Text("From 1 minute up to 10 hours.")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)

                if let durationMessage {
                    errorText(durationMessage)
                }
            }
        }
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(Typography.captionEmphasis)
            .foregroundStyle(Palette.inkSoft.color)
    }

    private func errorText(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.tomato.color)

            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Palette.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Validation

    private var parsedDuration: Int? {
        let trimmed = durationText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return Int(trimmed)
    }

    private var validationErrors: [ManualEntryValidationError] {
        ManualEntryFactory.validationErrors(
            categoryID: selectedCategoryID,
            start: startDate,
            durationMinutes: parsedDuration
        )
    }

    private var categoryMessage: String? {
        guard attemptedSave, validationErrors.contains(.missingCategory) else { return nil }
        return "Choose a category for this entry."
    }

    private var startMessage: String? {
        guard attemptedSave, validationErrors.contains(.startInFuture) else { return nil }
        return "Start time can't be in the future."
    }

    private var durationHasError: Bool {
        guard attemptedSave else { return false }
        let errors = validationErrors
        return errors.contains(.invalidDuration) || errors.contains(.durationTooLong)
    }

    private var durationMessage: String? {
        guard attemptedSave else { return nil }
        let errors = validationErrors
        if errors.contains(.invalidDuration) {
            return "Enter a whole number of minutes, at least \(ManualEntryFactory.minimumMinutes)."
        }
        if errors.contains(.durationTooLong) {
            return "Keep entries to 10 hours (\(ManualEntryFactory.maximumMinutes) minutes) or less."
        }
        return nil
    }

    // MARK: - Actions

    private func save() {
        let errors = validationErrors
        guard errors.isEmpty,
              let categoryID = selectedCategoryID,
              let minutes = parsedDuration,
              let session = ManualEntryFactory.makeSession(
                  categoryID: categoryID,
                  start: startDate,
                  durationMinutes: minutes
              ) else {
            attemptedSave = true
            return
        }

        modelContext.insert(session)
        do {
            try modelContext.save()
        } catch {
            modelContext.delete(session)
            saveError = "Couldn't save this entry. Please try again."
            return
        }

        saveError = nil
        onSaved(session)
        dismiss()
    }
}

#if DEBUG
#Preview("Manual entry — light") {
    ManualEntryView(categories: ManualEntryPreview.categories) { _ in }
        .modelContainer(for: [FocusCategory.self, FocusSession.self], inMemory: true)
        .preferredColorScheme(.light)
}

#Preview("Manual entry — dark") {
    ManualEntryView(categories: ManualEntryPreview.categories) { _ in }
        .modelContainer(for: [FocusCategory.self, FocusSession.self], inMemory: true)
        .preferredColorScheme(.dark)
}

private enum ManualEntryPreview {
    @MainActor
    static let categories: [FocusCategory] = [
        FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0),
        FocusCategory(name: "Hafalan", colorHex: "#7C9A6E", sortOrder: 1),
        FocusCategory(name: "Murajaah", colorHex: "#6F7FB0", sortOrder: 2),
        FocusCategory(name: "Tafsir", colorHex: "#C9A45C", sortOrder: 3),
    ]
}
#endif
