//
//  FocusNgajiSharedTests.swift
//  FocusNgajiTests
//
//  Smoke tests proving the Swift Testing target is wired into the FocusNgaji
//  scheme and CI. Domain rule tests arrive with their milestones (M1-5+).
//

import Testing
@testable import FocusNgaji

struct FocusNgajiSharedTests {

    @Test func appNameMatchesProductName() {
        #expect(FocusNgajiShared.appName == "FocusNgaji")
    }

    @Test func placeholderWidgetKindIsStable() {
        #expect(FocusNgajiShared.placeholderWidgetKind == "FocusNgajiPlaceholderWidget")
    }
}
