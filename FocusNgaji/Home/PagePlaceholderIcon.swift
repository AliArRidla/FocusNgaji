//
//  PagePlaceholderIcon.swift
//  FocusNgaji
//
//  Small rounded icon tile used by the "coming soon" cards on the Summary and
//  Settings placeholders until their pages are built (#19, #20), and by the
//  calendar's empty-week card (#17).
//

import SwiftUI

struct PagePlaceholderIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(Palette.tomato.color)
            .frame(width: 44, height: 44)
            .background(
                Palette.canvas.color,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
