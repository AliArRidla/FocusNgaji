//
//  SummaryPreviewData.swift
//  FocusNgaji
//
//  In-memory SwiftData container with a realistic seed for SwiftUI previews of
//  the summary page and its detail pages. Preview-only (`#if DEBUG`).
//

#if DEBUG
import Foundation
import SwiftData

enum SummaryPreviewData {
    @MainActor
    static func container() -> ModelContainer {
        let configuration = ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: FocusCategory.self, FocusSession.self,
                configurations: configuration
            )
        } catch {
            fatalError("Preview container failed: \(error)")
        }

        let context = container.mainContext
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        let tilawah = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B", systemImage: "book", sortOrder: 0)
        let hafalan = FocusCategory(name: "Hafalan", colorHex: "#7C9A6E", systemImage: "brain.head.profile", sortOrder: 1)
        let murajaah = FocusCategory(name: "Murajaah", colorHex: "#6F7FB0", systemImage: "arrow.triangle.2.circlepath", sortOrder: 2)
        let tafsir = FocusCategory(name: "Tafsir", colorHex: "#C9A45C", systemImage: "lightbulb", sortOrder: 3)
        context.insert(tilawah)
        context.insert(hafalan)
        context.insert(murajaah)
        context.insert(tafsir)

        func at(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: offset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        func completed(_ category: FocusCategory, _ offset: Int, _ hour: Int, _ minutes: Int) -> FocusSession {
            let start = at(offset, hour)
            let end = start.addingTimeInterval(TimeInterval(minutes * 60))
            return FocusSession(
                categoryID: category.id,
                startDate: start,
                endDate: end,
                plannedMinutes: minutes,
                status: .completed,
                stopReason: .timeUp,
                completedDate: end,
                elapsedSeconds: minutes * 60,
                tomatoSpawned: true
            )
        }

        func stopped(_ category: FocusCategory, _ offset: Int, _ hour: Int, _ minutes: Int) -> FocusSession {
            let start = at(offset, hour)
            return FocusSession(
                categoryID: category.id,
                startDate: start,
                endDate: start.addingTimeInterval(25 * 60),
                plannedMinutes: 25,
                status: .stopped,
                stopReason: .userStopped,
                completedDate: start.addingTimeInterval(TimeInterval(minutes * 60)),
                elapsedSeconds: minutes * 60,
                tomatoSpawned: true
            )
        }

        // Today: a varied day with several good tomatoes and one bad tomato.
        context.insert(completed(tilawah, 0, 7, 25))
        context.insert(completed(tilawah, 0, 8, 25))
        context.insert(completed(tilawah, 0, 9, 25))
        context.insert(completed(hafalan, 0, 11, 25))
        context.insert(completed(tilawah, 0, 14, 25))
        context.insert(stopped(tafsir, 0, 15, 12))
        context.insert(completed(tafsir, 0, 16, 30))
        context.insert(completed(murajaah, 0, 19, 40))
        context.insert(completed(tilawah, 0, 20, 25))

        // Earlier days: a five-day streak and a calmer previous week.
        context.insert(completed(tilawah, -1, 9, 25))
        context.insert(completed(hafalan, -1, 17, 25))
        context.insert(completed(tilawah, -2, 8, 25))
        context.insert(completed(murajaah, -2, 20, 25))
        context.insert(completed(hafalan, -3, 9, 25))
        context.insert(completed(tilawah, -4, 10, 25))
        context.insert(completed(tafsir, -5, 16, 25))
        context.insert(stopped(hafalan, -5, 18, 10))
        context.insert(completed(tilawah, -8, 9, 25))
        context.insert(completed(tilawah, -9, 9, 25))
        context.insert(completed(murajaah, -10, 20, 25))

        try? context.save()
        return container
    }
}
#endif
