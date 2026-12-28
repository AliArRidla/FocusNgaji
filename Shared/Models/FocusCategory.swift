//
//  FocusCategory.swift
//  FocusNgaji
//
//  Created by Ali on 26/12/26.
//

import Foundation
import SwiftData

/// A recitation category (Tilawah, Hafalan, Murajaah, Tafsir, or a custom one).
///
/// Stored properties all carry defaults so the model stays lightweight to seed
/// and migration-friendly for a future sync (DECISIONS.md P-04). No
/// `@Attribute(.unique)` for the same reason — `id` is unique by construction.
@Model
final class FocusCategory {
    /// Stable identity for widgets, intents, and future sync.
    var id: UUID = UUID()
    /// Localizable default at seed time; user renames are stored as-is.
    var name: String = ""
    /// Hex colour string, e.g. `#EE7D2B`.
    var colorHex: String = "#EE7D2B"
    /// SF Symbol shown in chips and the calendar legend.
    var systemImage: String = "book"
    /// Per-category focus duration in minutes.
    var focusMinutes: Int = 25
    /// Chip and list order.
    var sortOrder: Int = 0
    /// Soft delete so historical sessions keep their category.
    var isArchived: Bool = false

    /// - Parameters:
    ///   - id: Stable identity; defaults to a fresh UUID.
    ///   - name: Display name (required).
    ///   - colorHex: Category colour; defaults to the tomato orange.
    ///   - systemImage: SF Symbol name; defaults to `book`.
    ///   - focusMinutes: Per-category duration; defaults to 25.
    ///   - sortOrder: Chip/list order; defaults to 0.
    ///   - isArchived: Soft-delete flag; defaults to `false`.
    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#EE7D2B",
        systemImage: String = "book",
        focusMinutes: Int = 25,
        sortOrder: Int = 0,
        isArchived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.systemImage = systemImage
        self.focusMinutes = focusMinutes
        self.sortOrder = sortOrder
        self.isArchived = isArchived
    }
}
