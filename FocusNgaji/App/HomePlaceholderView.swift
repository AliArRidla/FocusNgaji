//
//  HomePlaceholderView.swift
//  FocusNgaji
//
//  Temporary launch screen proving the scaffold builds and runs on the design
//  system tokens. Replaced by the SpriteKit home in M3.
//

import SwiftUI

struct HomePlaceholderView: View {
    var body: some View {
        ZStack {
            ScreenBackground()

            VStack(spacing: 8) {
                Text(FocusNgajiShared.appName)
                    .font(Typography.screenTitle)
                    .foregroundStyle(Palette.ink.color)

                Text("Design system ready — home scene arrives in M3")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }
}

#Preview("Home placeholder — light") {
    HomePlaceholderView()
        .preferredColorScheme(.light)
}

#Preview("Home placeholder — dark") {
    HomePlaceholderView()
        .preferredColorScheme(.dark)
}
