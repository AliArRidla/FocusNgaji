//
//  HomeView.swift
//  FocusNgaji
//
//  The Home screen, adapted from Dzikr Tracking's `ContentView`: a full-screen
//  gradient with a transparent SpriteKit `TomatoScene` in front, the large
//  rounded duration label (tap → duration picker), the single category
//  selector under it (tap → category picker), and the Start button at 25%
//  from the bottom. Home is the centre page of the four-page `PagerCanvas`
//  (swipe right → settings, up → summary, left → calendar; H-05, H-06).
//  Full-screen pickers fade in over the same layout, the preparing overlay
//  covers the AlarmKit prompt, and the focus screen sits on top while a
//  session runs (DECISIONS.md H-01–H-06; ARCHITECTURE.md §6).
//
//  Unlike Dzikr's `@AppStorage("selectedMinutes")`, the duration lives on the
//  selected `FocusCategory`, so switching categories shows that category's
//  duration and a picker change is stored back on it (H-04). The tomato pile
//  is derived from finished sessions for the selected range (today / week /
//  month) and synced to the scene by session id.
//

import SpriteKit
import SwiftData
import SwiftUI
import UIKit

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]

    @State private var session = FocusSessionController()
    @State private var selectedCategoryID: UUID?
    @AppStorage(AppSettings.Key.pileRange)
    private var pileRangeRaw = AppSettings.Defaults.pileRange.rawValue
    @State private var showDurationPicker = false
    @State private var showCategoryPicker = false
    @State private var showStopwatchNotice = false
    @State private var pager = PagerCanvasController()

    // Initial size only; `.resizeFill` makes the scene follow SpriteView.
    // Deliberately smaller than the readiness threshold in `TomatoScene` so
    // the pile is not spawned until the scene has the real screen size.
    @State private var gameScene: TomatoScene = {
        let scene = TomatoScene()
        scene.size = CGSize(width: 300, height: 250)
        scene.scaleMode = .resizeFill
        return scene
    }()

    private let settings = AppSettings()

    private var isHomeContentHidden: Bool {
        showDurationPicker || showCategoryPicker || session.isFocusScreenVisible
    }

    /// Selected category: the last one picked on Home (settings), falling back
    /// to the first non-archived category in sort order.
    private var selectedCategory: FocusCategory? {
        if let id = selectedCategoryID,
           let match = categories.first(where: { $0.id == id && !$0.isArchived }) {
            return match
        }
        return categories.first(where: { !$0.isArchived })
    }

    private var activeCategories: [FocusCategory] {
        categories.filter { !$0.isArchived }
    }

    /// Pile window persisted by Settings (`focusngaji.pileRange`), observed
    /// live so a change on the Settings page reaches Home immediately.
    private var pileRange: PileRange {
        PileRange(rawValue: pileRangeRaw) ?? AppSettings.Defaults.pileRange
    }

    /// Duration shown on Home: the selected category's own duration.
    private var selectedMinutes: Int {
        selectedCategory?.focusMinutes ?? 0
    }

    private var timerText: String {
        FocusTimeFormatter.string(forSeconds: max(0, selectedMinutes) * 60)
    }

    /// Category of the running session, used for the focus screen's label and tint.
    private var activeCategory: FocusCategory? {
        guard let id = session.activeSession?.categoryID else { return nil }
        return categories.first { $0.id == id }
    }

    /// The pile for the selected range (H-02), derived from finished sessions.
    private var pileTomatoes: [PileTomato] {
        TomatoPileProvider.tomatoes(
            in: sessions,
            range: pileRange,
            now: Date()
        )
    }

    var body: some View {
        ZStack {
            // Four-page canvas: Home at the centre, settings to the left
            // (swipe right), calendar to the right (swipe left), summary
            // below (swipe up) (H-05, #16).
            pagerContent

            // Duration picker: fades in over the Home layout (H-04, #12).
            if showDurationPicker {
                DurationPickerView(
                    minutes: durationBinding,
                    isPresented: $showDurationPicker
                )
                .transition(.opacity)
                .zIndex(1)
            }

            // Category picker: horizontally scrollable chips (H-03).
            if showCategoryPicker {
                CategoryPickerView(
                    categories: activeCategories,
                    selectedID: selectedCategory?.id,
                    onSelect: selectCategory,
                    onDismiss: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            showCategoryPicker = false
                        }
                    }
                )
                .transition(.opacity)
                .zIndex(1)
            }

            // Preparing the alarm (including any AlarmKit permission prompt).
            if session.phase == .preparing {
                preparingOverlay
                    .transition(.opacity)
                    .zIndex(2)
            }

            // Focus screen replaces the Home content for a running session.
            if session.isFocusScreenVisible {
                FocusView(controller: session, category: activeCategory)
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: session.isFocusScreenVisible)
        .statusBarHidden(session.isFocusScreenVisible)
        .onAppear {
            refreshFromSettings()
            configureScenePan()
            updateSceneState()
        }
        .task {
            session.configure(modelContext: modelContext)
            await session.restoreActiveSession()
            updateSceneState()
        }
        // Sync the derived pile into the scene whenever sessions or the
        // selected range change. Diffing by session id means a session that
        // just finished spawns exactly one tomato.
        .onChange(of: pileTomatoes, initial: true) { _, tomatoes in
            gameScene.reload(with: tomatoes)
        }
        .onChange(of: showDurationPicker) { _, _ in
            updateSceneState()
        }
        .onChange(of: showCategoryPicker) { _, _ in
            updateSceneState()
        }
        .onChange(of: session.phase) { _, _ in
            updateSceneState()
        }
        .onChange(of: pager.page) { _, _ in
            updateSceneState()
        }
        .onChange(of: session.isFocusScreenVisible) { _, visible in
            UIApplication.shared.isIdleTimerDisabled = visible
            updateSceneState()
        }
        .onChange(of: scenePhase) { _, newPhase in
            updateSceneState()
            if newPhase == .active {
                refreshFromSettings()
            }
            Task { await session.handleScenePhase(newPhase) }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            gameScene.setActive(false)
        }
        .alert("Unable to Start Focus", isPresented: errorBinding) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                session.dismissError()
            }
            Button("OK", role: .cancel) {
                session.dismissError()
            }
        } message: {
            Text(session.errorMessage ?? "")
        }
        .alert("Stopwatch Coming Soon", isPresented: $showStopwatchNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Stopwatch mode will be added in a later update. For now, choose 5 minutes or more.")
        }
    }

    // MARK: - Paged canvas

    private var pagerContent: some View {
        PagerCanvas(controller: pager) {
            homeCanvas
        } calendar: {
            CalendarPage { pager.show(.home) }
        } summary: {
            SummaryPage { pager.show(.home) }
        } settings: {
            SettingsPage { pager.show(.home) }
        }
    }

    /// Home slab: shared gradient (V-01, V-08), the transparent tomato pile,
    /// the timer + category overlay, and the Start button.
    private var homeCanvas: some View {
        ZStack {
            // The Home gradient is drawn by `PagerCanvas`'s shared backdrop,
            // which cross-fades it with the flat canvas while pages move.

            SpriteView(scene: gameScene, options: [.allowsTransparency])
                .ignoresSafeArea()
                .opacity(isHomeContentHidden ? 0 : 1)
                .allowsHitTesting(!isHomeContentHidden)
                .accessibilityElement(children: .ignore)
                .accessibilityHidden(isHomeContentHidden)
                .accessibilityLabel(Text(pileAccessibilityLabel))

            timerAndCategoryOverlay

            startButtonOverlay
        }
    }

    // MARK: - Overlays

    /// Big rounded duration (tap → duration picker) and the single category
    /// selector underneath (`Tilawah ›`, tap → chip picker). The block is
    /// centred around 34% of the screen height, like Dzikr's timer block.
    private var timerAndCategoryOverlay: some View {
        GeometryReader { geo in
            VStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        showDurationPicker = true
                    }
                } label: {
                    Text(timerText)
                        .font(Typography.timer)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(Palette.timer.color)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Duration"))
                .accessibilityValue(Text(durationAccessibilityValue))
                .accessibilityHint(Text("Opens the duration picker"))

                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        showCategoryPicker = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        if let category = selectedCategory {
                            Circle()
                                .fill(Color(hex: category.colorHex) ?? Palette.tomato.color)
                                .frame(width: 10, height: 10)
                        }

                        Text(selectedCategory?.name ?? "Category")
                            .font(Typography.selectorLabel)
                            .foregroundStyle(Palette.ink.color)
                            .lineLimit(1)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Palette.inkSoft.color.opacity(0.7))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .solidFill(in: Capsule(), fill: Palette.surface.color)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Category"))
                .accessibilityValue(Text(selectedCategory?.name ?? "None"))
                .accessibilityHint(Text("Opens the category picker"))
            }
            .frame(maxWidth: geo.size.width)
            .position(
                x: geo.size.width / 2,
                y: geo.size.height * HomeLayout.timerCenterRatio
            )
        }
        .ignoresSafeArea()
        .opacity(isHomeContentHidden ? 0 : 1)
        .allowsHitTesting(!isHomeContentHidden)
    }

    private var startButtonOverlay: some View {
        GeometryReader { geo in
            PrimaryCapsuleButton(startTitle) {
                startSession()
            }
            // Report the measured button size so the scene's capsule obstacle
            // matches it exactly and tomatoes collide with the button (H-03).
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { size in
                gameScene.setStartButtonSize(size)
            }
            .disabled(selectedCategory == nil || session.phase != .idle)
            .opacity(isHomeContentHidden ? 0 : 1)
            .allowsHitTesting(!isHomeContentHidden)
            .position(
                x: geo.size.width / 2,
                y: geo.size.height * (1 - HomeLayout.buttonBottomRatio)
            )
        }
        .ignoresSafeArea()
    }

    private var preparingOverlay: some View {
        ZStack {
            Palette.canvas.color.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .tint(Palette.ink.color)
                Text("Preparing…")
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Preparing focus session"))
    }

    // MARK: - Derived text

    private var startTitle: String {
        session.phase == .preparing ? "Preparing…" : "Start Focus"
    }

    private var durationAccessibilityValue: String {
        selectedMinutes == 0 ? "Stopwatch" : "\(selectedMinutes) minutes"
    }

    private var pileAccessibilityLabel: String {
        let count = pileTomatoes.count
        return "Tomato pile, \(count) tomato\(count == 1 ? "" : "es")"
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

    /// Writes the picker's confirmed duration to the selected category (H-04).
    private var durationBinding: Binding<Int> {
        Binding(
            get: { selectedMinutes },
            set: { newValue in
                guard let category = selectedCategory else { return }
                category.focusMinutes = newValue
                try? modelContext.save()
            }
        )
    }

    // MARK: - Actions

    private func startSession() {
        guard let category = selectedCategory, session.phase == .idle else { return }
        let minutes = category.focusMinutes
        guard minutes > 0 else {
            // The engine also rejects stopwatch until #9; Dzikr showed a
            // dedicated notice instead of the alarm-permission alert.
            showStopwatchNotice = true
            return
        }
        Task {
            await session.start(category: category, minutes: minutes)
        }
    }

    private func selectCategory(_ category: FocusCategory) {
        selectedCategoryID = category.id
        settings.selectedCategoryID = category.id
        withAnimation(.easeInOut(duration: 0.3)) {
            showCategoryPicker = false
        }
    }

    /// Loads the persisted category (e.g. after the app comes back to the
    /// foreground). The pile range is not copied here: Home reads
    /// `focusngaji.pileRange` through `@AppStorage` so Settings edits apply
    /// live.
    private func refreshFromSettings() {
        if let storedID = settings.selectedCategoryID,
           categories.contains(where: { $0.id == storedID && !$0.isArchived }) {
            selectedCategoryID = storedID
        }
    }

    /// Forwards empty-space drags in the scene to the pager. Touches that land
    /// on a tomato stay with the scene for drag/throw, so page swipes and
    /// tomato dragging never fight (H-05, #16).
    private func configureScenePan() {
        gameScene.onCanvasPanChanged = { [pager] translation in
            if !pager.isDragging {
                pager.beginDrag()
            }
            pager.updateDrag(translation: translation)
        }
        gameScene.onCanvasPanEnded = { [pager] translation in
            pager.endDrag(translation: translation)
        }
        gameScene.onCanvasPanCancelled = { [pager] in
            pager.cancelDrag()
        }
    }

    /// Pauses the scene and stops accelerometer updates whenever Home is
    /// hidden (duration/category picker, preparing, focus screen, another
    /// pager page, app not active) so the physics never runs unseen or drains
    /// the battery (H-01, ARCHITECTURE.md §11).
    private func updateSceneState() {
        let sceneActive = pager.page == .home
            && !isHomeContentHidden
            && session.phase != .preparing
            && scenePhase == .active
        gameScene.setActive(sceneActive)
    }
}

#if DEBUG
#Preview("Home — light") {
    HomeView()
        .modelContainer(for: [FocusCategory.self, FocusSession.self], inMemory: true)
        .preferredColorScheme(.light)
}

#Preview("Home — dark") {
    HomeView()
        .modelContainer(for: [FocusCategory.self, FocusSession.self], inMemory: true)
        .preferredColorScheme(.dark)
}
#endif
