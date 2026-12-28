//
//  DefaultCategories.swift
//  FocusNgaji
//
//  The four built-in categories (DECISIONS.md S-02, V-03) and their one-time
//  seed. Kept free of UI so it can be called from the app entry point and
//  exercised directly by tests without an App or View.
//

import Foundation
import SwiftData

enum DefaultCategories {
    /// Static description of one built-in category.
    struct Seed: Equatable, Sendable {
        let name: String
        let colorHex: String
        let systemImage: String
    }

    /// Tilawah, Hafalan, Murajaah, Tafsir in chip order, with the V-03 colours.
    static let all: [Seed] = [
        Seed(name: "Tilawah", colorHex: "#EE7D2B", systemImage: "book"),
        Seed(name: "Hafalan", colorHex: "#7C9A6E", systemImage: "brain.head.profile"),
        Seed(name: "Murajaah", colorHex: "#6F7FB0", systemImage: "arrow.triangle.2.circlepath"),
        Seed(name: "Tafsir", colorHex: "#C9A45C", systemImage: "lightbulb"),
    ]

    /// Inserts the four built-in categories the first time the app runs.
    ///
    /// Idempotent: once `settings.didSeedCategories` is `true` the function is a
    /// no-op, so deleting every category later does not bring the seeds back.
    /// If the flag was lost but the store already holds categories, nothing is
    /// inserted and the flag is restored. Either way the flag ends up `true`.
    ///
    /// - Parameters:
    ///   - context: SwiftData context to insert into and save.
    ///   - settings: Source of the persisted seed flag.
    /// - Returns: The number of categories inserted (4 on the first run, otherwise 0).
    @discardableResult
    static func seedIfNeeded(in context: ModelContext, settings: AppSettings) throws -> Int {
        guard !settings.didSeedCategories else { return 0 }

        var inserted = 0
        if try context.fetchCount(FetchDescriptor<FocusCategory>()) == 0 {
            for (index, seed) in all.enumerated() {
                context.insert(
                    FocusCategory(
                        name: seed.name,
                        colorHex: seed.colorHex,
                        systemImage: seed.systemImage,
                        sortOrder: index
                    )
                )
                inserted += 1
            }
            try context.save()
        }

        settings.didSeedCategories = true
        return inserted
    }
}
