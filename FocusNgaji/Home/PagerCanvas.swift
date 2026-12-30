//
//  PagerCanvas.swift
//  FocusNgaji
//
//  The four-page canvas that carries Home, the weekly calendar, the summary,
//  and settings (DECISIONS.md H-05, H-06, V-08; ARCHITECTURE.md §6). One
//  observable controller owns the current page and drag translation;
//  `PagerCanvas` draws the four full-screen slabs inside a clipped,
//  full-screen container over one shared backdrop. That backdrop cross-fades
//  between the Home gradient and the flat `canvas` as the canvas moves
//  (`PagerLayout.backdropBlend`), and the pages themselves draw no opaque
//  background inside the pager, so pages slide over one continuous surface
//  instead of meeting at a hard seam.
//
//  Gesture ownership:
//  - Non-home slabs carry a SwiftUI `DragGesture` that only moves back along
//    the axis they came from (their return swipe). Vertical scrolling on those
//    pages keeps working because the gesture is simultaneous.
//  - The controller latches every drag to one axis once it leaves the dead
//    zone (`PagerLayout.dragAxis`), so Home cannot be dragged diagonally, a
//    mostly vertical scroll on Calendar/Summary never slides the page, and
//    Calendar only ever moves horizontally back to Home.
//  - Home has no SwiftUI drag gesture. Its SpriteKit scene owns touches:
//    touches on a tomato drag/throw it, and touches on empty space are
//    forwarded here as pan callbacks, so page swipes never fight tomato
//    dragging.
//
//  The canvas ignores the safe area so slabs cover the whole screen; the
//  window's real safe-area insets are measured separately and passed to the
//  pages through `pagerSafeAreaInsets`.
//

import Observation
import SwiftUI
import UIKit

// MARK: - Controller

/// Owns the paged canvas: which page is showing, the live drag translation,
/// and the spring that settles a released drag onto its target page.
@MainActor
@Observable
final class PagerCanvasController {
    /// The page the canvas is resting on (or settling towards).
    private(set) var page: PagerPage = .home
    /// True while a finger is dragging the canvas.
    private(set) var isDragging = false
    /// The canvas translation during a drag, already clamped to existing pages.
    private(set) var dragTranslation: CGSize = .zero
    /// Size of the full-screen canvas, kept up to date by `PagerCanvas`.
    private(set) var screenSize: CGSize = .zero
    /// Mirrors `accessibilityReduceMotion`; shortens the settle when on.
    var reduceMotion = false

    /// The axis the current drag is locked to, decided once the finger has
    /// travelled beyond `PagerLayout.axisLockDistance`. Nil before then and
    /// between drags, so a drag can never switch axes halfway through.
    private(set) var dragAxis: PagerDragAxis?

    /// Translation of the current page when the drag began.
    private var dragStart: CGSize = .zero

    /// Current translation of the canvas: the dragged position while a finger
    /// is down, otherwise the current page's resting position.
    var translation: CGSize {
        isDragging ? dragTranslation : restingTranslation
    }

    /// Where the canvas rests while showing `page`.
    var restingTranslation: CGSize {
        PagerLayout.restingTranslation(for: page, screenSize: screenSize)
    }

    /// Keeps geometry in sync with the canvas size (first layout, rotation).
    func updateScreenSize(_ size: CGSize) {
        guard size != screenSize else { return }
        screenSize = size
        if isDragging {
            dragTranslation = PagerLayout.clampedTranslation(
                dragTranslation,
                from: page,
                screenSize: size
            )
        }
    }

    /// Starts a drag from the current page's resting position.
    func beginDrag() {
        guard !isDragging, screenSize.width > 0, screenSize.height > 0 else { return }
        isDragging = true
        dragStart = restingTranslation
        dragTranslation = dragStart
        dragAxis = nil
    }

    /// Updates the drag with the total translation since the drag began
    /// (x right, y down, points). The first movement past
    /// `PagerLayout.axisLockDistance` latches the drag to one axis and every
    /// later update stays on that axis, so pages never slide diagonally.
    func updateDrag(translation: CGSize) {
        guard isDragging else { return }
        if dragAxis == nil {
            dragAxis = PagerLayout.dragAxis(for: translation)
        }
        guard let axis = dragAxis else {
            // Inside the dead zone: stay where the drag started.
            dragTranslation = PagerLayout.clampedTranslation(
                dragStart,
                from: page,
                screenSize: screenSize
            )
            return
        }
        dragTranslation = PagerLayout.lockedTranslation(
            from: dragStart,
            drag: translation,
            axis: axis,
            page: page,
            screenSize: screenSize
        )
    }

    /// Ends the drag and settles on the page the gesture earned.
    func endDrag(translation: CGSize) {
        guard isDragging else { return }
        updateDrag(translation: translation)
        let target = PagerLayout.targetPage(
            for: dragTranslation,
            from: page,
            screenSize: screenSize
        )
        settle(on: target, animated: true)
    }

    /// Cancels the drag and springs back to the current page.
    func cancelDrag() {
        guard isDragging else { return }
        settle(on: page, animated: true)
    }

    /// Moves straight to `newPage` — the back arrow on a non-home page, or a
    /// VoiceOver page action.
    func show(_ newPage: PagerPage) {
        settle(on: newPage, animated: true)
    }

    private func settle(on target: PagerPage, animated: Bool) {
        let resting = PagerLayout.restingTranslation(for: target, screenSize: screenSize)
        let changes = {
            self.page = target
            self.isDragging = false
            self.dragAxis = nil
            self.dragTranslation = resting
        }
        if animated {
            withAnimation(animation) {
                changes()
            }
        } else {
            changes()
        }
    }

    private var animation: Animation {
        reduceMotion
            ? .easeOut(duration: 0.2)
            : .spring(response: 0.42, dampingFraction: 0.9)
    }
}

// MARK: - Safe area environment

extension EnvironmentValues {
    /// Window safe-area insets for pages inside the full-screen paged canvas.
    @Entry var pagerSafeAreaInsets: EdgeInsets = EdgeInsets()

    /// True while a page is hosted inside `PagerCanvas`. The pager draws one
    /// shared cross-fading backdrop, so `PagerPageScaffold` skips its own
    /// opaque `canvas` background and lets the backdrop show through; outside
    /// the pager (previews, standalone use) the scaffold still paints it.
    @Entry var pagerDrawsBackdrop: Bool = false
}

// MARK: - Canvas view

/// Full-screen clipped canvas holding the four pages over one shared
/// backdrop.
///
/// The page contents are built **once** when the canvas is created and handed
/// to each slab as a stored value. `PagerCanvas.body` itself reads no
/// observable controller state, so dragging only re-evaluates the small
/// `PagerBackdrop` and `PagerSlab` wrappers (their offset and hit testing) —
/// the heavy page bodies (Home, Calendar, Summary, Settings) are not rebuilt
/// on every drag frame. That keeps swipes at full frame rate and makes the
/// pages feel solid the moment they settle.
struct PagerCanvas<HomeContent: View, CalendarContent: View, SummaryContent: View, SettingsContent: View>: View {
    let controller: PagerCanvasController

    private let homeContent: HomeContent
    private let calendarContent: CalendarContent
    private let summaryContent: SummaryContent
    private let settingsContent: SettingsContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var windowInsets = EdgeInsets()

    init(
        controller: PagerCanvasController,
        @ViewBuilder home: () -> HomeContent,
        @ViewBuilder calendar: () -> CalendarContent,
        @ViewBuilder summary: () -> SummaryContent,
        @ViewBuilder settings: () -> SettingsContent
    ) {
        self.controller = controller
        // Evaluate the page builders once here instead of on every body pass.
        self.homeContent = home()
        self.calendarContent = calendar()
        self.summaryContent = summary()
        self.settingsContent = settings()
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                PagerBackdrop(controller: controller, screenSize: geo.size)

                PagerSlab(controller: controller, page: .home, screenSize: geo.size, content: homeContent)
                PagerSlab(controller: controller, page: .calendar, screenSize: geo.size, content: calendarContent)
                PagerSlab(controller: controller, page: .summary, screenSize: geo.size, content: summaryContent)
                PagerSlab(controller: controller, page: .settings, screenSize: geo.size, content: settingsContent)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .background(Palette.canvas.color)
            .clipped()
            .environment(\.pagerSafeAreaInsets, windowInsets)
            .environment(\.pagerDrawsBackdrop, true)
            .background {
                WindowSafeAreaProbe { insets in
                    if insets != windowInsets {
                        windowInsets = insets
                    }
                }
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: Text("Open Calendar")) {
                controller.show(.calendar)
            }
            .accessibilityAction(named: Text("Open Summary")) {
                controller.show(.summary)
            }
            .accessibilityAction(named: Text("Open Settings")) {
                controller.show(.settings)
            }
            .onAppear {
                controller.reduceMotion = reduceMotion
                controller.updateScreenSize(geo.size)
            }
            .onChange(of: geo.size) { _, size in
                controller.updateScreenSize(size)
            }
            .onChange(of: reduceMotion) { _, value in
                controller.reduceMotion = value
            }
        }
        .ignoresSafeArea()
    }
}

/// The single backdrop behind every slab: the Home gradient and the flat
/// `canvas` cross-fade by `PagerLayout.backdropBlend` (0 = Home at rest, 1 =
/// any other page at rest), so at rest each page shows exactly its V-08
/// background while a swipe transitions one continuous surface instead of two
/// tiles. Isolated in its own view so only this layer re-evaluates while the
/// canvas moves.
private struct PagerBackdrop: View {
    let controller: PagerCanvasController
    let screenSize: CGSize

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let blend = PagerLayout.backdropBlend(
            translation: controller.translation,
            screenSize: screenSize
        )
        ZStack {
            Palette.canvas.color
            Palette.screenGradient(for: colorScheme)
                .opacity(1 - blend)
        }
        .ignoresSafeArea()
    }
}

/// One full-screen page slab at its tile position plus the live translation.
/// Only the current page accepts touches and VoiceOver. The controller's
/// `translation` and `page` are read here — in the small wrapper — so the
/// page's own view body is untouched while the canvas moves.
private struct PagerSlab<Content: View>: View {
    let controller: PagerCanvasController
    let page: PagerPage
    let screenSize: CGSize
    let content: Content

    @ViewBuilder
    var body: some View {
        let isCurrent = controller.page == page
        let tile = PagerLayout.tileOffset(for: page, screenSize: screenSize)
        let translation = controller.translation

        let slabContent = content
            .frame(width: screenSize.width, height: screenSize.height, alignment: .topLeading)
            .offset(
                x: tile.width + translation.width,
                y: tile.height + translation.height
            )
            .allowsHitTesting(isCurrent)
            .accessibilityHidden(!isCurrent)

        if page == .home {
            // Touches on Home belong to `TomatoScene`, which forwards
            // empty-space pans to the controller as page swipes.
            slabContent
        } else {
            // Global coordinates: the slab itself moves with the pager while
            // dragging, so local coordinates would cancel out the gesture.
            slabContent.simultaneousGesture(
                DragGesture(minimumDistance: 12, coordinateSpace: .global)
                    .onChanged { value in
                        guard isCurrent else { return }
                        if !controller.isDragging {
                            controller.beginDrag()
                        }
                        controller.updateDrag(translation: value.translation)
                    }
                    .onEnded { value in
                        guard isCurrent, controller.isDragging else { return }
                        controller.endDrag(translation: value.translation)
                    }
            )
        }
    }
}

// MARK: - Window safe-area probe

/// Measures the hosting window's safe-area insets. The full-screen canvas
/// ignores the safe area, so `GeometryReader` reports zero insets; the pages
/// still need the real values to keep their headers and footers clear of the
/// status bar and home indicator.
private struct WindowSafeAreaProbe: UIViewRepresentable {
    let onChange: (EdgeInsets) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.onChange = onChange
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.onChange = onChange
        uiView.reportIfNeeded()
    }

    final class ProbeView: UIView {
        var onChange: ((EdgeInsets) -> Void)?
        private var lastReported: EdgeInsets?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            reportIfNeeded()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            reportIfNeeded()
        }

        func reportIfNeeded() {
            guard let window else { return }
            let safe = window.safeAreaInsets
            let insets = EdgeInsets(
                top: safe.top,
                leading: safe.left,
                bottom: safe.bottom,
                trailing: safe.right
            )
            guard insets != lastReported else { return }
            lastReported = insets
            let handler = onChange
            // Defer so a report triggered from `updateUIView` never mutates
            // SwiftUI state in the middle of a view update.
            DispatchQueue.main.async {
                handler?(insets)
            }
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Pager canvas") {
    @Previewable @State var controller = PagerCanvasController()
    PagerCanvas(controller: controller) {
        ZStack {
            ScreenBackground(style: .gradient)
            Text("Home")
                .font(Typography.screenTitle)
                .foregroundStyle(Palette.ink.color)
        }
    } calendar: {
        PagerPageScaffold(title: "Calendar", subtitle: "Your week at a glance", onBack: {}) {
            Text("Calendar content")
                .font(Typography.body)
                .foregroundStyle(Palette.ink.color)
                .cardPanel()
        }
    } summary: {
        PagerPageScaffold(title: "Summary", subtitle: "Where your focus went", onBack: {}) {
            Text("Summary content")
                .font(Typography.body)
                .foregroundStyle(Palette.ink.color)
                .cardPanel()
        }
    } settings: {
        PagerPageScaffold(title: "Settings", subtitle: "Durations, categories, and more", onBack: {}) {
            Text("Settings content")
                .font(Typography.body)
                .foregroundStyle(Palette.ink.color)
                .cardPanel()
        }
    }
}
#endif
