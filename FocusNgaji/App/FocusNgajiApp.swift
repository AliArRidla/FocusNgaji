//
//  FocusNgajiApp.swift
//  FocusNgaji
//

import SwiftUI
import SwiftData

@main
struct FocusNgajiApp: App {
    private let container: ModelContainer

    init() {
        do {
            let container = try ModelContainer(for: FocusCategory.self, FocusSession.self)
            let settings = AppSettings()
            try DefaultCategories.seedIfNeeded(in: container.mainContext, settings: settings)
            self.container = container
        } catch {
            fatalError("Failed to set up SwiftData: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            HomePlaceholderView()
        }
        .modelContainer(container)
    }
}
