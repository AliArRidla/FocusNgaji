//
//  PagerLayoutTests.swift
//  FocusNgajiTests
//
//  Covers the four-page canvas (#16, DECISIONS.md H-05, H-06): tile and
//  resting positions, drag clamping at the canvas edges, flip thresholds
//  and directions, and the observable controller's drag lifecycle.
//
//  Directions follow H-05 literally with the content following the finger:
//  swipe right → settings (sits left of Home), swipe left → calendar (sits
//  right of Home), swipe up → summary (sits below Home). Calendar and
//  Settings swapped sides on Dec 30, 2026 at the owner's request.
//

import CoreGraphics
import Testing
@testable import FocusNgaji

struct PagerLayoutTests {
    private let screen = CGSize(width: 393, height: 852)
    private var horizontalThreshold: CGFloat { PagerLayout.threshold(forDimension: screen.width) }
    private var verticalThreshold: CGFloat { PagerLayout.threshold(forDimension: screen.height) }

    // MARK: - Resting positions and tiles

    @Test func restingTranslationsPlaceEachPageAtTheScreenOrigin() {
        #expect(PagerLayout.restingTranslation(for: .home, screenSize: screen) == .zero)
        #expect(PagerLayout.restingTranslation(for: .calendar, screenSize: screen) == CGSize(width: -393, height: 0))
        #expect(PagerLayout.restingTranslation(for: .summary, screenSize: screen) == CGSize(width: 0, height: -852))
        #expect(PagerLayout.restingTranslation(for: .settings, screenSize: screen) == CGSize(width: 393, height: 0))
    }

    @Test func tileOffsetsAreTheInverseOfTheRestingTranslation() {
        let expected: [PagerPage: CGSize] = [
            .home: .zero,
            .calendar: CGSize(width: 393, height: 0),
            .summary: CGSize(width: 0, height: 852),
            .settings: CGSize(width: -393, height: 0),
        ]
        for page in PagerPage.allCases {
            let tile = PagerLayout.tileOffset(for: page, screenSize: screen)
            let resting = PagerLayout.restingTranslation(for: page, screenSize: screen)
            #expect(tile == expected[page])
            #expect(tile.width + resting.width == 0)
            #expect(tile.height + resting.height == 0)
        }
    }

    @Test func settingsSitsLeftOfHomeAndCalendarSitsRightOfHome() {
        // H-05 revision (Dec 30, 2026): settings on the left, calendar on the right.
        let settingsTile = PagerLayout.tileOffset(for: .settings, screenSize: screen)
        let calendarTile = PagerLayout.tileOffset(for: .calendar, screenSize: screen)
        #expect(settingsTile == CGSize(width: -393, height: 0))
        #expect(calendarTile == CGSize(width: 393, height: 0))
        #expect(settingsTile.width < 0)
        #expect(calendarTile.width > 0)
    }

    // MARK: - Clamping

    @Test func homeDragIsClampedToTheFourNeighbours() {
        // Horizontal drags ignore the vertical delta; there is nothing below Home.
        let farRight = PagerLayout.clampedTranslation(
            CGSize(width: 2000, height: 500), from: .home, screenSize: screen
        )
        #expect(farRight == CGSize(width: 393, height: 0))

        let farLeft = PagerLayout.clampedTranslation(
            CGSize(width: -2000, height: -5000), from: .home, screenSize: screen
        )
        #expect(farLeft == CGSize(width: -393, height: -852))

        let inside = PagerLayout.clampedTranslation(
            CGSize(width: 50, height: -60), from: .home, screenSize: screen
        )
        #expect(inside == CGSize(width: 50, height: -60))

        // A downward drag has no page below Home and stays at rest.
        let downward = PagerLayout.clampedTranslation(
            CGSize(width: 0, height: 300), from: .home, screenSize: screen
        )
        #expect(downward == .zero)
    }

    @Test func calendarDragOnlyMovesBetweenHomeAndCalendar() {
        // Calendar rests at -W: moving further left is nothing, moving right
        // goes towards Home and stops at 0.
        let beyondResting = PagerLayout.clampedTranslation(
            CGSize(width: -900, height: 200), from: .calendar, screenSize: screen
        )
        #expect(beyondResting == CGSize(width: -393, height: 0))

        let pastHome = PagerLayout.clampedTranslation(
            CGSize(width: 90, height: 40), from: .calendar, screenSize: screen
        )
        #expect(pastHome == .zero)
    }

    @Test func settingsDragOnlyMovesBetweenHomeAndSettings() {
        // Settings rests at +W: moving further right is nothing, moving left
        // goes towards Home and stops at 0.
        let beyondResting = PagerLayout.clampedTranslation(
            CGSize(width: 900, height: -100), from: .settings, screenSize: screen
        )
        #expect(beyondResting == CGSize(width: 393, height: 0))

        let pastHome = PagerLayout.clampedTranslation(
            CGSize(width: -80, height: 10), from: .settings, screenSize: screen
        )
        #expect(pastHome == .zero)
    }

    @Test func summaryDragOnlyMovesBetweenHomeAndSummary() {
        let beyondResting = PagerLayout.clampedTranslation(
            CGSize(width: 120, height: -1500), from: .summary, screenSize: screen
        )
        #expect(beyondResting == CGSize(width: 0, height: -852))

        let pastHome = PagerLayout.clampedTranslation(
            CGSize(width: -30, height: 90), from: .summary, screenSize: screen
        )
        #expect(pastHome == .zero)
    }

    // MARK: - Thresholds

    @Test func thresholdIsTwentyPercentClampedBetween60And220Points() {
        #expect(abs(PagerLayout.threshold(forDimension: 393) - 78.6) < 0.001)
        #expect(abs(PagerLayout.threshold(forDimension: 852) - 170.4) < 0.001)
        #expect(PagerLayout.threshold(forDimension: 200) == 60)
        #expect(PagerLayout.threshold(forDimension: 300) == 60)
        #expect(PagerLayout.threshold(forDimension: 2000) == 220)
    }

    // MARK: - Home target

    @Test func swipingRightPastTheThresholdOpensSettings() {
        #expect(PagerLayout.targetPage(for: CGSize(width: horizontalThreshold, height: 0), from: .home, screenSize: screen) == .settings)
        #expect(PagerLayout.targetPage(for: CGSize(width: horizontalThreshold - 0.5, height: 0), from: .home, screenSize: screen) == .home)
    }

    @Test func swipingLeftPastTheThresholdOpensCalendar() {
        #expect(PagerLayout.targetPage(for: CGSize(width: -horizontalThreshold, height: 0), from: .home, screenSize: screen) == .calendar)
        #expect(PagerLayout.targetPage(for: CGSize(width: -horizontalThreshold + 0.5, height: 0), from: .home, screenSize: screen) == .home)
    }

    @Test func swipingUpPastTheThresholdOpensSummary() {
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: -verticalThreshold), from: .home, screenSize: screen) == .summary)
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: -verticalThreshold + 0.5), from: .home, screenSize: screen) == .home)
        // There is nothing below Home.
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: verticalThreshold), from: .home, screenSize: screen) == .home)
    }

    @Test func theDominantAxisDecidesOnHome() {
        // Mostly horizontal (rightward): settings, even though the vertical delta is non-zero.
        #expect(PagerLayout.targetPage(for: CGSize(width: 120, height: 90), from: .home, screenSize: screen) == .settings)
        // Mostly vertical (upward) and past the vertical threshold: summary,
        // even though the horizontal delta is under the horizontal threshold.
        #expect(PagerLayout.targetPage(for: CGSize(width: 70, height: -200), from: .home, screenSize: screen) == .summary)
        // Diagonal with neither axis past its own threshold stays on Home.
        #expect(PagerLayout.targetPage(for: CGSize(width: 70, height: -90), from: .home, screenSize: screen) == .home)
        // A mostly vertical drag downward stays on Home (no page below).
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: 400), from: .home, screenSize: screen) == .home)
    }

    // MARK: - Axis lock

    @Test func dragAxisStaysOpenInsideTheDeadZoneAndThenPicksTheDominantAxis() {
        // Below the 8 pt dead zone nothing is latched yet.
        #expect(PagerLayout.dragAxis(for: .zero) == nil)
        #expect(PagerLayout.dragAxis(for: CGSize(width: 3, height: -2)) == nil)
        #expect(PagerLayout.dragAxis(for: CGSize(width: 7.9, height: 0)) == nil)

        // Once past the dead zone the axis with more travel wins.
        #expect(PagerLayout.dragAxis(for: CGSize(width: 8, height: 1)) == .horizontal)
        #expect(PagerLayout.dragAxis(for: CGSize(width: -8, height: 1)) == .horizontal)
        #expect(PagerLayout.dragAxis(for: CGSize(width: 1, height: -8)) == .vertical)
        #expect(PagerLayout.dragAxis(for: CGSize(width: -1, height: 8)) == .vertical)
        // A perfectly even diagonal falls back to horizontal; the latched
        // axis still keeps the drag on one line.
        #expect(PagerLayout.dragAxis(for: CGSize(width: 20, height: 20)) == .horizontal)
    }

    @Test func lockedTranslationKeepsOnlyTheLatchedAxis() {
        let diagonal = CGSize(width: 120, height: -60)

        // On Home both axes start at zero: the off-axis component is dropped.
        #expect(
            PagerLayout.lockedTranslation(
                from: .zero,
                drag: diagonal,
                axis: .horizontal,
                page: .home,
                screenSize: screen
            ) == CGSize(width: 120, height: 0)
        )
        #expect(
            PagerLayout.lockedTranslation(
                from: .zero,
                drag: diagonal,
                axis: .vertical,
                page: .home,
                screenSize: screen
            ) == CGSize(width: 0, height: -60)
        )

        // Calendar rests at -W: a horizontal drag towards Home (+x) moves it
        // one line only, a vertical drag leaves it exactly at rest.
        let calendarRest = PagerLayout.restingTranslation(for: .calendar, screenSize: screen)
        #expect(
            PagerLayout.lockedTranslation(
                from: calendarRest,
                drag: CGSize(width: 100, height: 80),
                axis: .horizontal,
                page: .calendar,
                screenSize: screen
            ) == CGSize(width: -293, height: 0)
        )
        #expect(
            PagerLayout.lockedTranslation(
                from: calendarRest,
                drag: CGSize(width: 100, height: 80),
                axis: .vertical,
                page: .calendar,
                screenSize: screen
            ) == calendarRest
        )

        // Summary rests at -H: only vertical movement moves it.
        let summaryRest = PagerLayout.restingTranslation(for: .summary, screenSize: screen)
        #expect(
            PagerLayout.lockedTranslation(
                from: summaryRest,
                drag: CGSize(width: 120, height: 200),
                axis: .horizontal,
                page: .summary,
                screenSize: screen
            ) == summaryRest
        )
        #expect(
            PagerLayout.lockedTranslation(
                from: summaryRest,
                drag: CGSize(width: 120, height: 200),
                axis: .vertical,
                page: .summary,
                screenSize: screen
            ) == CGSize(width: 0, height: -652)
        )
    }

    // MARK: - Return targets

    @Test func calendarReturnsHomeOnlyWithAnOppositeSwipePastTheThreshold() {
        // Calendar rests at -W, so returning Home means dragging right (+x).
        let resting = PagerLayout.restingTranslation(for: .calendar, screenSize: screen).width
        #expect(PagerLayout.targetPage(for: CGSize(width: resting + horizontalThreshold + 0.5, height: 0), from: .calendar, screenSize: screen) == .home)
        #expect(PagerLayout.targetPage(for: CGSize(width: resting + horizontalThreshold - 0.5, height: 0), from: .calendar, screenSize: screen) == .calendar)
        // Swiping further left or vertically on calendar keeps it in place.
        #expect(PagerLayout.targetPage(for: CGSize(width: resting - 60, height: 0), from: .calendar, screenSize: screen) == .calendar)
        #expect(PagerLayout.targetPage(for: CGSize(width: resting, height: -500), from: .calendar, screenSize: screen) == .calendar)
    }

    @Test func settingsReturnsHomeOnlyWithAnOppositeSwipePastTheThreshold() {
        // Settings rests at +W, so returning Home means dragging left (-x).
        let resting = PagerLayout.restingTranslation(for: .settings, screenSize: screen).width
        #expect(PagerLayout.targetPage(for: CGSize(width: resting - horizontalThreshold - 0.5, height: 0), from: .settings, screenSize: screen) == .home)
        #expect(PagerLayout.targetPage(for: CGSize(width: resting - horizontalThreshold + 0.5, height: 0), from: .settings, screenSize: screen) == .settings)
        // Swiping further right or vertically on settings keeps it in place.
        #expect(PagerLayout.targetPage(for: CGSize(width: resting + 60, height: 0), from: .settings, screenSize: screen) == .settings)
        #expect(PagerLayout.targetPage(for: CGSize(width: resting, height: 400), from: .settings, screenSize: screen) == .settings)
    }

    @Test func summaryReturnsHomeOnlyWithASwipeDownPastTheThreshold() {
        let resting = PagerLayout.restingTranslation(for: .summary, screenSize: screen).height
        // Summary rests at -H, so returning to Home means dragging back down (+y).
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: resting + verticalThreshold + 0.5), from: .summary, screenSize: screen) == .home)
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: resting + verticalThreshold - 0.5), from: .summary, screenSize: screen) == .summary)
        // Swiping further up or sideways on summary keeps it in place.
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: resting - 60), from: .summary, screenSize: screen) == .summary)
        #expect(PagerLayout.targetPage(for: CGSize(width: 300, height: resting), from: .summary, screenSize: screen) == .summary)
    }

    // MARK: - Backdrop blend

    @Test func backdropBlendIsZeroOnHomeAndOneOnEveryOtherRestingPage() {
        #expect(PagerLayout.backdropBlend(translation: .zero, screenSize: screen) == 0)
        for page in PagerPage.allCases where page != .home {
            let resting = PagerLayout.restingTranslation(for: page, screenSize: screen)
            #expect(PagerLayout.backdropBlend(translation: resting, screenSize: screen) == 1)
        }
    }

    @Test func backdropBlendFollowsTheDragPlaneByPlane() {
        // Halfway from Home to each neighbour.
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: screen.width / 2, height: 0), screenSize: screen) == 0.5)
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: -screen.width / 2, height: 0), screenSize: screen) == 0.5)
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: 0, height: -screen.height / 2), screenSize: screen) == 0.5)

        // A quarter of the way back from a resting page is still mostly canvas.
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: screen.width * 0.75, height: 0), screenSize: screen) == 0.75)
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: -screen.width * 0.75, height: 0), screenSize: screen) == 0.75)
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: 0, height: -screen.height * 0.75), screenSize: screen) == 0.75)
    }

    @Test func backdropBlendClampsAndUsesTheFurthestAxis() {
        // Beyond the resting position never blends past flat canvas.
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: 2000, height: -3000), screenSize: screen) == 1)
        // Diagonal drag from Home: the axis that travelled furthest wins.
        #expect(
            PagerLayout.backdropBlend(translation: CGSize(width: screen.width / 2, height: -screen.height / 4), screenSize: screen) == 0.5
        )
        #expect(
            PagerLayout.backdropBlend(translation: CGSize(width: screen.width / 10, height: -screen.height / 2), screenSize: screen) == 0.5
        )
        // A screen without a size has nothing to blend.
        #expect(PagerLayout.backdropBlend(translation: CGSize(width: 200, height: -400), screenSize: .zero) == 0)
    }

    @Test func zeroScreenSizeFallsBackToTheCurrentPage() {
        let zero = CGSize.zero
        #expect(PagerLayout.clampedTranslation(CGSize(width: 100, height: -100), from: .home, screenSize: zero) == .zero)
        #expect(PagerLayout.targetPage(for: CGSize(width: 100, height: 0), from: .home, screenSize: zero) == .home)
        #expect(PagerLayout.targetPage(for: CGSize(width: 0, height: 500), from: .summary, screenSize: zero) == .summary)
    }
}

// MARK: - Controller

struct PagerCanvasControllerTests {
    private let screen = CGSize(width: 393, height: 852)

    private func makeController() -> PagerCanvasController {
        let controller = PagerCanvasController()
        controller.reduceMotion = true
        controller.updateScreenSize(screen)
        return controller
    }

    @Test func startsOnHomeAtTheOrigin() {
        let controller = makeController()
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
        #expect(!controller.isDragging)
    }

    @Test func draggingRightPastTheThresholdFlipsToSettings() {
        let controller = makeController()
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 100, height: 0))
        #expect(controller.isDragging)
        #expect(controller.translation == CGSize(width: 100, height: 0))

        controller.endDrag(translation: CGSize(width: 100, height: 0))
        #expect(controller.page == .settings)
        #expect(!controller.isDragging)
        #expect(controller.translation == CGSize(width: 393, height: 0))
    }

    @Test func shortDragSnapsBackToHome() {
        let controller = makeController()
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 20, height: 0))
        controller.endDrag(translation: CGSize(width: 20, height: 0))
        #expect(controller.page == .home)
        #expect(!controller.isDragging)
        #expect(controller.translation == .zero)
    }

    @Test func draggingLeftOpensCalendarAndSwipingRightReturnsHome() {
        let controller = makeController()
        controller.beginDrag()
        controller.endDrag(translation: CGSize(width: -120, height: 0))
        #expect(controller.page == .calendar)
        #expect(controller.translation == CGSize(width: -393, height: 0))

        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 120, height: 0))
        #expect(controller.translation == CGSize(width: -273, height: 0))
        controller.endDrag(translation: CGSize(width: 120, height: 0))
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
    }

    @Test func draggingUpOpensSummaryAndSwipingDownReturnsHome() {
        let controller = makeController()
        controller.beginDrag()
        controller.endDrag(translation: CGSize(width: 0, height: -220))
        #expect(controller.page == .summary)
        #expect(controller.translation == CGSize(width: 0, height: -852))

        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 0, height: 220))
        #expect(controller.translation == CGSize(width: 0, height: -632))
        controller.endDrag(translation: CGSize(width: 0, height: 220))
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
    }

    @Test func draggingDownOnHomeStaysOnHome() {
        let controller = makeController()
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 0, height: 300))
        // Nothing lies below Home, so the drag never moves the canvas.
        #expect(controller.translation == .zero)
        controller.endDrag(translation: CGSize(width: 0, height: 300))
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
    }

    @Test func dragIsClampedAtTheCanvasEdges() {
        let controller = makeController()

        // Horizontal drag past the right edge stops at +W; the vertical
        // component is dropped because the drag is latched horizontally.
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 2000, height: 500))
        #expect(controller.translation == CGSize(width: 393, height: 0))
        controller.cancelDrag()

        // A fresh vertical drag past the top edge stops at -H.
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 10, height: -5000))
        #expect(controller.translation == CGSize(width: 0, height: -852))
        controller.cancelDrag()
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
    }

    @Test func diagonalDragFromHomeLocksToItsFirstAxisAndStaysLocked() {
        // Horizontal-dominant start: the canvas only moves sideways even
        // when the finger later travels far downwards.
        let horizontal = makeController()
        horizontal.beginDrag()
        horizontal.updateDrag(translation: CGSize(width: 100, height: 60))
        #expect(horizontal.dragAxis == .horizontal)
        #expect(horizontal.translation == CGSize(width: 100, height: 0))
        horizontal.updateDrag(translation: CGSize(width: 140, height: 300))
        #expect(horizontal.translation == CGSize(width: 140, height: 0))
        horizontal.endDrag(translation: CGSize(width: 140, height: 300))
        #expect(horizontal.page == .settings)
        #expect(horizontal.dragAxis == nil)

        // Vertical-dominant start: the canvas only moves up/down even when
        // the finger later travels far sideways.
        let vertical = makeController()
        vertical.beginDrag()
        vertical.updateDrag(translation: CGSize(width: 40, height: -120))
        #expect(vertical.dragAxis == .vertical)
        #expect(vertical.translation == CGSize(width: 0, height: -120))
        vertical.updateDrag(translation: CGSize(width: 300, height: -200))
        #expect(vertical.translation == CGSize(width: 0, height: -200))
        vertical.endDrag(translation: CGSize(width: 300, height: -200))
        #expect(vertical.page == .summary)
    }

    @Test func tinyMovementInsideTheDeadZoneDoesNotNudgeTheCanvas() {
        let controller = makeController()
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 4, height: -3))
        #expect(controller.dragAxis == nil)
        #expect(controller.translation == .zero)
        controller.endDrag(translation: CGSize(width: 4, height: -3))
        #expect(controller.page == .home)
    }

    @Test func verticalDragOnCalendarScrollsInsteadOfSlidingThePage() {
        let controller = makeController()
        controller.show(.calendar)
        #expect(controller.translation == CGSize(width: -393, height: 0))
        controller.beginDrag()
        // Mostly vertical (scroll): the page stays exactly at rest.
        controller.updateDrag(translation: CGSize(width: 30, height: 200))
        #expect(controller.dragAxis == .vertical)
        #expect(controller.translation == CGSize(width: -393, height: 0))
        controller.endDrag(translation: CGSize(width: 30, height: 200))
        #expect(controller.page == .calendar)

        // A fresh horizontal drag towards Home (+x) moves it on one line only,
        // and past the flip threshold it returns Home.
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 100, height: 60))
        #expect(controller.dragAxis == .horizontal)
        #expect(controller.translation == CGSize(width: -293, height: 0))
        controller.endDrag(translation: CGSize(width: 100, height: 60))
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
    }

    @Test func horizontalDragOnSummaryNeverSlidesThePage() {
        let controller = makeController()
        controller.show(.summary)
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 120, height: 10))
        #expect(controller.dragAxis == .horizontal)
        #expect(controller.translation == CGSize(width: 0, height: -852))
        controller.endDrag(translation: CGSize(width: 120, height: 10))
        #expect(controller.page == .summary)
    }

    @Test func cancelDragSpringsBackToTheCurrentPage() {
        let controller = makeController()
        controller.beginDrag()
        controller.updateDrag(translation: CGSize(width: 150, height: 0))
        controller.cancelDrag()
        #expect(controller.page == .home)
        #expect(!controller.isDragging)
        #expect(controller.translation == .zero)

        // Cancelling without a drag in progress is a no-op.
        controller.cancelDrag()
        #expect(controller.page == .home)
    }

    @Test func showMovesDirectlyBetweenPages() {
        let controller = makeController()
        controller.show(.settings)
        #expect(controller.page == .settings)
        #expect(controller.translation == CGSize(width: 393, height: 0))

        controller.show(.home)
        #expect(controller.page == .home)
        #expect(controller.translation == .zero)
    }

    @Test func dragsWithoutABeginAreIgnored() {
        let controller = makeController()
        controller.updateDrag(translation: CGSize(width: 200, height: 0))
        controller.endDrag(translation: CGSize(width: 200, height: 0))
        #expect(controller.page == .home)
        #expect(!controller.isDragging)
    }

    @Test func screenSizeChangesKeepTheRestingTranslationInSync() {
        let controller = makeController()
        controller.show(.summary)
        controller.updateScreenSize(CGSize(width: 852, height: 393))
        #expect(controller.translation == CGSize(width: 0, height: -393))
    }
}
