//
//  HomePlaceholderView.swift
//  FocusNgaji
//
//  Temporary launch screen proving the scaffold builds and runs on the design
//  system tokens, and giving the session engine a Start button until the real
//  SpriteKit home arrives in M3.
//

import SwiftData
import SwiftUI

struct HomePlaceholderView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]

    @State private var session = FocusSessionController()

    var body: some View {
        ZStack {
            if session.isFocusScreenVisible {
                FocusView(controller: session, category: activeCategory)
                    .transition(.opacity)
            } else {
                homeContent
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.isFocusScreenVisible)
        .task {
            session.configure(modelContext: modelContext)
            await session.restoreActiveSession()
        }
        .onChange(of: scenePhase) { _, newPhase in
            Task { await session.handleScenePhase(newPhase) }
        }
        .alert("Unable to Start Focus", isPresented: errorBinding) {
            Button("OK", role: .cancel) {
                session.dismissError()
            }
        } message: {
            Text(session.errorMessage ?? "")
        }
    }

    private var homeContent: some View {
        ZStack {
            ScreenBackground()

            VStack(spacing: 16) {
                Text(FocusNgajiShared.appName)
                    .font(Typography.screenTitle)
                    .foregroundStyle(Palette.ink.color)

                Text("Design system ready — home scene arrives in M3")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)

                PrimaryCapsuleButton(startTitle) {
                    startSession()
                }
                .disabled(selectedCategory == nil || session.phase != .idle)

                if let category = selectedCategory {
                    Text("\(category.name) · \(AppSettings().focusMinutes) min")
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }

    private var startTitle: String {
        session.phase == .preparing ? "Preparing…" : "Start"
    }

    /// Last category picked on Home (settings), falling back to the first
    /// non-archived category in sort order.
    private var selectedCategory: FocusCategory? {
        if let id = AppSettings().selectedCategoryID,
           let match = categories.first(where: { $0.id == id && !$0.isArchived }) {
            return match
        }
        return categories.first(where: { !$0.isArchived }) ?? categories.first
    }

    /// Category of the running session, used for the focus screen's label and tint.
    private var activeCategory: FocusCategory? {
        guard let id = session.activeSession?.categoryID else { return nil }
        return categories.first { $0.id == id }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { session.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    session.dismissError()
                }
            }
        )
    }

    private func startSession() {
        guard let category = selectedCategory else { return }
        let minutes = AppSettings().focusMinutes
        Task {
            await session.start(category: category, minutes: minutes)
        }
    }
}

#Preview("Home placeholder — light") {
    HomePlaceholderView()
        .modelContainer(for: [FocusCategory.self, FocusSession.self], inMemory: true)
        .preferredColorScheme(.light)
}

#Preview("Home placeholder — dark") {
    HomePlaceholderView()
        .modelContainer(for: [FocusCategory.self, FocusSession.self], inMemory: true)
        .preferredColorScheme(.dark)
}
