//
//  CategoriesView.swift
//  FocusNgaji
//
//  Category management, opened from Settings → Categories (#20, S-02, H-07).
//  Lists active categories first (colour dot, name, focus duration, chevron)
//  and archived ones in their own section, with a note explaining that
//  archived categories stay out of Home and new entries while their sessions
//  remain in the calendar and summary. "Add Category" and each row open
//  `CategoryEditorView`, where a category can be renamed, recolored, given
//  its own focus duration, archived/unarchived, or deleted.
//

import SwiftData
import SwiftUI

struct CategoriesView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]

    @State private var editorTarget: CategoryEditorTarget?

    private var activeCategories: [FocusCategory] {
        categories.filter { !$0.isArchived }
    }

    private var archivedCategories: [FocusCategory] {
        categories.filter(\.isArchived)
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    titleBlock
                    activeSection

                    if !archivedCategories.isEmpty {
                        archivedSection
                    }

                    PillButton(
                        SettingsFormatting.addCategoryTitle,
                        systemImage: "plus",
                        imagePlacement: .leading,
                        variant: .tonal,
                        expands: true
                    ) {
                        editorTarget = CategoryEditorTarget(id: "new", category: nil)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .pinnedHeader {
                HStack(spacing: 10) {
                    CircleIconButton(
                        systemImage: "chevron.left",
                        accessibilityLabel: "Back to Settings"
                    ) {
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
            dismiss()
        }
        .fullScreenCover(item: $editorTarget) { target in
            CategoryEditorView(category: target.category)
        }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(SettingsFormatting.categoriesPageTitle)
                .font(Typography.screenTitle)
                .foregroundStyle(Palette.ink.color)
                .accessibilityAddTraits(.isHeader)

            Text(SettingsFormatting.categoriesPageSubtitle)
                .font(Typography.bodyEmphasis)
                .foregroundStyle(Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 2)
    }

    // MARK: - Active categories

    @ViewBuilder
    private var activeSection: some View {
        if activeCategories.isEmpty {
            CardPanel(style: .grouped, padding: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(archivedCategories.isEmpty
                         ? SettingsFormatting.emptyCategoriesTitle
                         : SettingsFormatting.emptyActiveCategoriesTitle)
                        .font(Typography.bodyEmphasis)
                        .foregroundStyle(Palette.ink.color)

                    Text(archivedCategories.isEmpty
                         ? SettingsFormatting.emptyCategoriesMessage
                         : SettingsFormatting.emptyActiveCategoriesMessage)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        } else {
            SettingsCard {
                ForEach(activeCategories) { category in
                    categoryRow(category)
                }
            }
        }
    }

    // MARK: - Archived categories

    private var archivedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingsSection(SettingsFormatting.archivedSectionTitle) {
                ForEach(archivedCategories) { category in
                    categoryRow(category)
                }
            }

            Text(SettingsFormatting.archivedNote)
                .font(Typography.caption)
                .foregroundStyle(Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Row

    private func categoryRow(_ category: FocusCategory) -> some View {
        Button {
            editorTarget = CategoryEditorTarget(id: category.id.uuidString, category: category)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Circle()
                    .fill(Color(hex: category.colorHex) ?? Palette.tomato.color)
                    .frame(width: 12, height: 12)
                    .opacity(category.isArchived ? 0.55 : 1)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.name)
                        .font(Typography.bodyEmphasis)
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(1)

                    if category.isArchived {
                        Text(SettingsFormatting.archivedRowSubtitle)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                    }
                }

                Spacer(minLength: 8)

                SettingsValueLabel(SettingsFormatting.focusDurationLabel(category.focusMinutes))

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft.color)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowButtonStyle())
    }
}

/// Identifies the editor cover: `"new"` for a fresh category, or the category's
/// UUID for an existing one.
private struct CategoryEditorTarget: Identifiable {
    let id: String
    let category: FocusCategory?
}

#if DEBUG
#Preview("Categories — light") {
    CategoriesView()
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Categories — dark") {
    CategoriesView()
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.dark)
}
#endif
