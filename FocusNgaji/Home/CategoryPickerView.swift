//
//  CategoryPickerView.swift
//  FocusNgaji
//
//  Full-screen picker opened from the category selector under the Home timer
//  (DECISIONS.md H-03). Shows the active categories as a horizontally
//  scrollable row of `CategoryChip`s, keeping ink text on neutral surfaces
//  (V-05). Choosing a chip selects it and closes the picker.
//

import SwiftUI

struct CategoryPickerView: View {
    let categories: [FocusCategory]
    let selectedID: UUID?
    let onSelect: (FocusCategory) -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Text("Category")
                        .font(Typography.screenTitle)
                        .foregroundStyle(Palette.ink.color)

                    Spacer()

                    CircleIconButton(
                        systemImage: "xmark",
                        accessibilityLabel: "Close category picker",
                        action: onDismiss
                    )
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)

                Spacer(minLength: 24)

                if categories.isEmpty {
                    Text("No categories yet.")
                        .font(Typography.body)
                        .foregroundStyle(Palette.inkSoft.color)
                        .frame(maxWidth: .infinity)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Pick the recitation you're focusing on.")
                            .font(Typography.body)
                            .foregroundStyle(Palette.inkSoft.color)
                            .padding(.horizontal, 24)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(categories, id: \.id) { category in
                                    CategoryChip(
                                        name: category.name,
                                        color: Color(hex: category.colorHex) ?? Palette.tomato.color,
                                        isSelected: category.id == selectedID
                                    ) {
                                        onSelect(category)
                                    }
                                }
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 4)
                        }
                        .accessibilityLabel(Text("Categories"))
                    }
                }

                Spacer(minLength: 24)
            }
        }
    }
}

#if DEBUG
#Preview("Category picker") {
    CategoryPickerView(
        categories: [
            FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", sortOrder: 0),
            FocusCategory(name: "Hafalan", colorHex: "#7C9A6E", sortOrder: 1),
            FocusCategory(name: "Murajaah", colorHex: "#6F7FB0", sortOrder: 2),
            FocusCategory(name: "Tafsir", colorHex: "#C9A45C", sortOrder: 3),
        ],
        selectedID: nil,
        onSelect: { _ in },
        onDismiss: {}
    )
}
#endif
