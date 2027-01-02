//
//  CategoryEditorView.swift
//  FocusNgaji
//
//  Add or edit one category, opened from `CategoriesView` (#20, S-02, H-07):
//  name with inline validation (non-empty, max 24 characters, unique), colour
//  from the V-03 presets or any colour via `ColorPicker`, per-category focus
//  duration, and for existing categories archive/unarchive and delete.
//
//  Edits are local until Save. Deleting asks for confirmation and only removes
//  the category row: sessions keep their `categoryID` and appear as
//  "Uncategorised" in the summary (and "Session" in the calendar), so history
//  is never lost. Archiving hides a category from Home and new entries while
//  keeping its sessions tinted and named. If the selected category is deleted,
//  the Home selection is cleared so Home falls back to the first active one.
//

import SwiftData
import SwiftUI
import UIKit

struct CategoryEditorView: View {
    let category: FocusCategory?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FocusCategory.sortOrder) private var allCategories: [FocusCategory]

    @State private var name: String
    @State private var colorHex: String
    @State private var customColor: Color
    @State private var focusMinutes: Int
    @State private var attemptedSave = false
    @State private var saveError: String?
    @State private var showFocusDurationPicker = false
    @State private var showDeleteConfirmation = false
    @FocusState private var nameFocused: Bool

    private let settings = AppSettings()

    /// - Parameter category: The category to edit, or `nil` to create a new one.
    init(category: FocusCategory?) {
        self.category = category

        let initialHex = (HexColor(hex: category?.colorHex ?? "") ?? Palette.Category.tilawah).hexString
        _name = State(initialValue: category?.name ?? "")
        _colorHex = State(initialValue: initialHex)
        _customColor = State(initialValue: Color(hex: initialHex) ?? Palette.Category.tilawah.color)
        _focusMinutes = State(initialValue: category?.focusMinutes ?? AppSettings.Defaults.focusMinutes)
    }

    // MARK: - Derived state

    private var isNew: Bool {
        category == nil
    }

    private var isArchived: Bool {
        category?.isArchived ?? false
    }

    private var otherNames: [String] {
        allCategories.filter { $0.id != category?.id }.map(\.name)
    }

    private var nextSortOrder: Int {
        SettingsFormatting.nextSortOrder(existing: allCategories.map(\.sortOrder))
    }

    private var nameError: String? {
        SettingsFormatting.categoryNameError(name, existingNames: otherNames)
    }

    private var nameHasError: Bool {
        attemptedSave && nameError != nil
    }

    private var nameMessage: String? {
        nameHasError ? nameError : nil
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    titleBlock

                    SettingsSection(SettingsFormatting.nameSectionTitle) {
                        nameField
                    }

                    SettingsSection(SettingsFormatting.colourSectionTitle) {
                        colourPicker
                    }

                    SettingsSection(SettingsFormatting.durationSectionTitle) {
                        focusDurationRow
                    }

                    if isArchived {
                        Text(SettingsFormatting.archivedNote)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                    }

                    actions
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .pinnedHeader {
                HStack(spacing: 10) {
                    CircleIconButton(
                        systemImage: "chevron.left",
                        accessibilityLabel: "Back to Categories"
                    ) {
                        nameFocused = false
                        dismiss()
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
        }
        .accessibilityAction(.escape) {
            nameFocused = false
            dismiss()
        }
        .sheet(isPresented: $showFocusDurationPicker) {
            SettingsOptionSheet(
                title: SettingsFormatting.focusDurationTitle,
                options: SettingsFormatting.focusOptions,
                selection: focusDurationPickerBinding,
                label: SettingsFormatting.minutesLabel
            )
        }
        .confirmationDialog(
            SettingsFormatting.deleteConfirmationTitle(categoryName: category?.name ?? ""),
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(SettingsFormatting.deleteCategoryTitle, role: .destructive) {
                deleteCategory()
            }
            Button(SettingsFormatting.cancelTitle, role: .cancel) {}
        } message: {
            Text(SettingsFormatting.deleteConfirmationMessage)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    nameFocused = false
                }
            }
        }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(isNew ? SettingsFormatting.newCategoryTitle : SettingsFormatting.editCategoryTitle)
                .font(Typography.screenTitle)
                .foregroundStyle(Palette.ink.color)
                .accessibilityAddTraits(.isHeader)

            Text(isNew ? SettingsFormatting.newCategorySubtitle : SettingsFormatting.editCategorySubtitle)
                .font(Typography.bodyEmphasis)
                .foregroundStyle(Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 2)
    }

    // MARK: - Name

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(SettingsFormatting.nameFieldPlaceholder, text: $name)
                .focused($nameFocused)
                .font(Typography.bodyEmphasis)
                .foregroundStyle(Palette.ink.color)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit {
                    nameFocused = false
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .solidFill(
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                    fill: Palette.surface.color
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            nameHasError ? Palette.tomato.color : Palette.line.color,
                            lineWidth: 1
                        )
                }
                .accessibilityLabel(Text(SettingsFormatting.nameSectionTitle))

            if let nameMessage {
                SettingsInlineError(nameMessage)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - Colour

    private var colourPicker: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ForEach(Palette.Category.presets, id: \.self) { preset in
                    paletteSwatch(preset)
                }

                Spacer(minLength: 0)
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(SettingsFormatting.customColourTitle)
                        .font(Typography.bodyEmphasis)
                        .foregroundStyle(Palette.ink.color)

                    Text(SettingsFormatting.customColourSubtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }

                Spacer(minLength: 8)

                ColorPicker(
                    SettingsFormatting.customColourTitle,
                    selection: customColourBinding,
                    supportsOpacity: false
                )
                .labelsHidden()
            }
        }
        .padding(.vertical, 12)
    }

    private func paletteSwatch(_ preset: HexColor) -> some View {
        let isSelected = colorHex.caseInsensitiveCompare(preset.hexString) == .orderedSame

        return Button {
            colorHex = preset.hexString
            customColor = preset.color
        } label: {
            Circle()
                .fill(preset.color)
                .frame(width: 34, height: 34)
                .padding(4)
                .overlay {
                    Circle()
                        .strokeBorder(
                            isSelected ? Palette.ink.color : Color.clear,
                            lineWidth: 2
                        )
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Colour \(preset.hexString)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var customColourBinding: Binding<Color> {
        Binding(
            get: { customColor },
            set: { newValue in
                customColor = newValue
                if let picked = HexColor(uiColor: UIColor(newValue)) {
                    colorHex = HexColor(
                        red: picked.red,
                        green: picked.green,
                        blue: picked.blue
                    ).hexString
                }
            }
        )
    }

    // MARK: - Focus duration

    private var focusDurationRow: some View {
        SettingsLinkRow(
            SettingsFormatting.focusDurationTitle,
            subtitle: SettingsFormatting.editorFocusDurationSubtitle,
            value: SettingsFormatting.focusDurationLabel(focusMinutes)
        ) {
            nameFocused = false
            showFocusDurationPicker = true
        }
    }

    private var focusDurationPickerBinding: Binding<Int> {
        Binding(
            get: { SettingsFormatting.focusPickerValue(focusMinutes) },
            set: { focusMinutes = $0 }
        )
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let saveError {
                SettingsInlineError(saveError)
            }

            Button {
                save()
            } label: {
                Label(
                    isNew ? SettingsFormatting.saveNewCategoryTitle : SettingsFormatting.saveChangesTitle,
                    systemImage: "checkmark"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primaryCapsule)

            if let category {
                PillButton(
                    category.isArchived
                        ? SettingsFormatting.unarchiveCategoryTitle
                        : SettingsFormatting.archiveCategoryTitle,
                    systemImage: category.isArchived ? "arrow.uturn.backward" : "archivebox",
                    imagePlacement: .leading,
                    variant: .outline,
                    expands: true
                ) {
                    setArchived(!category.isArchived)
                }

                PillButton(
                    SettingsFormatting.deleteCategoryTitle,
                    systemImage: "trash",
                    imagePlacement: .leading,
                    variant: .outline,
                    expands: true
                ) {
                    nameFocused = false
                    showDeleteConfirmation = true
                }
            }
        }
    }

    // MARK: - Persistence

    private func save() {
        nameFocused = false
        attemptedSave = true
        saveError = nil
        guard nameError == nil else { return }

        let trimmed = SettingsFormatting.trimmedCategoryName(name)
        let minutes = SettingsFormatting.normalizedFocusMinutes(focusMinutes)

        if let category {
            let previous = (
                name: category.name,
                colorHex: category.colorHex,
                focusMinutes: category.focusMinutes
            )
            category.name = trimmed
            category.colorHex = colorHex
            category.focusMinutes = minutes
            do {
                try modelContext.save()
            } catch {
                category.name = previous.name
                category.colorHex = previous.colorHex
                category.focusMinutes = previous.focusMinutes
                saveError = SettingsFormatting.saveCategoryErrorMessage
                return
            }
        } else {
            let newCategory = FocusCategory(
                name: trimmed,
                colorHex: colorHex,
                focusMinutes: minutes,
                sortOrder: nextSortOrder
            )
            modelContext.insert(newCategory)
            do {
                try modelContext.save()
            } catch {
                modelContext.delete(newCategory)
                saveError = SettingsFormatting.saveCategoryErrorMessage
                return
            }
        }

        dismiss()
    }

    private func setArchived(_ archived: Bool) {
        guard let category else { return }
        let previous = category.isArchived
        category.isArchived = archived
        do {
            try modelContext.save()
        } catch {
            category.isArchived = previous
            saveError = SettingsFormatting.saveCategoryErrorMessage
            return
        }
        dismiss()
    }

    /// Deletes the category row only; historical sessions keep their
    /// `categoryID` and are shown as "Uncategorised" in the summary.
    private func deleteCategory() {
        guard let category else { return }
        let categoryID = category.id
        modelContext.delete(category)
        do {
            try modelContext.save()
        } catch {
            saveError = SettingsFormatting.saveCategoryErrorMessage
            return
        }
        if settings.selectedCategoryID == categoryID {
            settings.selectedCategoryID = nil
        }
        dismiss()
    }
}

#if DEBUG
#Preview("Category editor — new — light") {
    CategoryEditorView(category: nil)
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Category editor — edit — light") {
    let container = SummaryPreviewData.container()
    let category = try? container.mainContext.fetch(FetchDescriptor<FocusCategory>()).first
    CategoryEditorView(category: category)
        .modelContainer(container)
        .preferredColorScheme(.light)
}

#Preview("Category editor — edit — dark") {
    let container = SummaryPreviewData.container()
    let category = try? container.mainContext.fetch(FetchDescriptor<FocusCategory>()).first
    CategoryEditorView(category: category)
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
#endif
