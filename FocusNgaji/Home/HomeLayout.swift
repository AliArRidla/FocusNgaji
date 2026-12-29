//
//  HomeLayout.swift
//  FocusNgaji
//
//  Shared positions for the Home canvas and the full-screen pickers that
//  replace it, so the Start button and the pickers' Done button sit at the
//  same place (DECISIONS.md H-03, H-04; Dzikr's `buttonBottomRatio`).
//

import CoreGraphics

enum HomeLayout {
    /// Centre of the timer + category selector block, as a fraction of the
    /// screen height (around one third of the way down).
    static let timerCenterRatio: CGFloat = 0.34

    /// Distance of the Start / Done button from the bottom edge (25%).
    static let buttonBottomRatio: CGFloat = 0.25
}
