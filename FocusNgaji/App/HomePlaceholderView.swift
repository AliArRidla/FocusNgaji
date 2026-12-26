//
//  HomePlaceholderView.swift
//  FocusNgaji
//
//  Temporary launch screen proving the scaffold builds and runs.
//  Replaced by the SpriteKit home and design system in M1-3 / M3.
//

import SwiftUI

struct HomePlaceholderView: View {
    var body: some View {
        ZStack {
            // Placeholder canvas value from docs/DECISIONS.md V-01 until tokens land in M1-3.
            Color(red: 0.941, green: 0.914, blue: 0.882)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                Text(FocusNgajiShared.appName)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.251, green: 0.212, blue: 0.184))

                Text("Scaffold ready — design system lands in M1-3")
                    .font(.footnote)
                    .foregroundStyle(Color(red: 0.467, green: 0.416, blue: 0.376))
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }
}

#Preview {
    HomePlaceholderView()
}
