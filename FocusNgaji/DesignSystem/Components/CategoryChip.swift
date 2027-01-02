//
//  CategoryChip.swift
//  FocusNgaji
//
//  Capsule chip for a recitation category: colour dot and selection ring for
//  identity, solid `surface` behind the text so labels always stay at ink
//  contrast (V-05, V-10 revised).
//

import SwiftUI

struct CategoryChip: View {
    private let name: String
    private let color: Color
    private let isSelected: Bool
    private let action: () -> Void

    /// - Parameters:
    ///   - name: Category name shown in the chip.
    ///   - color: Category colour used for the dot and the selected ring.
    ///   - isSelected: Whether this chip is the active category.
    ///   - action: Performed when the chip is tapped.
    init(name: String, color: Color, isSelected: Bool = false, action: @escaping () -> Void) {
        self.name = name
        self.color = color
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)

                Text(name)
                    .font(Typography.chipLabel)
                    .foregroundStyle(Palette.ink.color)
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .solidFill(in: Capsule(), fill: Palette.surface.color)
            .overlay {
                Capsule()
                    .strokeBorder(
                        isSelected ? color : Palette.line.color,
                        lineWidth: isSelected ? 2 : 1
                    )
                    .allowsHitTesting(false)
            }
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(ChipButtonStyle())
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

#if DEBUG
#Preview("Category chips") {
    ZStack {
        ScreenBackground()
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                CategoryChip(name: "Tilawah", color: Palette.Category.tilawah.color, isSelected: true) {}
                CategoryChip(name: "Hafalan", color: Palette.Category.hafalan.color) {}
            }
            HStack(spacing: 10) {
                CategoryChip(name: "Murajaah", color: Palette.Category.murajaah.color) {}
                CategoryChip(name: "Tafsir", color: Palette.Category.tafsir.color) {}
            }
        }
        .padding(24)
    }
}
#endif
