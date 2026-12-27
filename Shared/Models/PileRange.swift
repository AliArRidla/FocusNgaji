//
//  PileRange.swift
//  FocusNgaji
//
//  Time window of sessions shown in the Home tomato pile and picked in
//  Settings. Persisted by `AppSettings.pileRange` as its raw string.
//

import Foundation

/// Window of sessions visible in the tomato pile.
enum PileRange: String, Codable, Sendable, CaseIterable {
    case today
    case week
    case month
}
