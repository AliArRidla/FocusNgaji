//
//  FocusViewTests.swift
//  FocusNgajiTests
//
//  Covers the pure formatting behind the focus screen (#11). The hold gesture
//  and haptics are visual/hardware behaviour checked in previews and on device.
//

import Testing
@testable import FocusNgaji

struct FocusTimeFormatterTests {

    @Test func formatsMinutesAndSecondsBelowAnHour() {
        #expect(FocusTimeFormatter.string(forSeconds: 0) == "00:00")
        #expect(FocusTimeFormatter.string(forSeconds: 1) == "00:01")
        #expect(FocusTimeFormatter.string(forSeconds: 59) == "00:59")
        #expect(FocusTimeFormatter.string(forSeconds: 60) == "01:00")
        #expect(FocusTimeFormatter.string(forSeconds: 25 * 60) == "25:00")
        #expect(FocusTimeFormatter.string(forSeconds: 59 * 60 + 59) == "59:59")
    }

    @Test func switchesToHoursFromOneHourUp() {
        #expect(FocusTimeFormatter.string(forSeconds: 60 * 60) == "1:00:00")
        #expect(FocusTimeFormatter.string(forSeconds: 60 * 60 + 2 * 60 + 5) == "1:02:05")
        #expect(FocusTimeFormatter.string(forSeconds: 180 * 60) == "3:00:00")
    }

    @Test func clampsNegativeSecondsToZero() {
        #expect(FocusTimeFormatter.string(forSeconds: -1) == "00:00")
        #expect(FocusTimeFormatter.string(forSeconds: -900) == "00:00")
        #expect(FocusTimeFormatter.spokenString(forSeconds: -5) == "0 seconds")
    }

    @Test func spokenStringReadsTimeInWords() {
        #expect(FocusTimeFormatter.spokenString(forSeconds: 25 * 60) == "25 minutes")
        #expect(FocusTimeFormatter.spokenString(forSeconds: 65) == "1 minute 5 seconds")
        #expect(FocusTimeFormatter.spokenString(forSeconds: 60 * 60) == "1 hour")
        #expect(FocusTimeFormatter.spokenString(forSeconds: 60 * 60 + 2 * 60 + 5) == "1 hour 2 minutes 5 seconds")
    }

    @Test func spokenStringKeepsZeroSecondsOnlyWhenNoLargerUnitExists() {
        #expect(FocusTimeFormatter.spokenString(forSeconds: 0) == "0 seconds")
        #expect(FocusTimeFormatter.spokenString(forSeconds: 1) == "1 second")
        #expect(FocusTimeFormatter.spokenString(forSeconds: 60) == "1 minute")
        #expect(FocusTimeFormatter.spokenString(forSeconds: 60 * 60 + 60) == "1 hour 1 minute")
    }

    @Test func shortDurationUsesCompactUnits() {
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 0) == "0 s")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 1) == "1 s")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 59) == "59 s")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 60) == "1 m")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 25 * 60) == "25 m")
        // Leftover seconds under a minute are dropped, never rounded up.
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 59 * 60 + 59) == "59 m")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 60 * 60) == "1 h")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 60 * 60 + 60) == "1 h 1 m")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 90 * 60) == "1 h 30 m")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: 10 * 60 * 60) == "10 h")
    }

    @Test func shortDurationClampsNegativeSeconds() {
        #expect(FocusTimeFormatter.shortDuration(forSeconds: -1) == "0 s")
        #expect(FocusTimeFormatter.shortDuration(forSeconds: -900) == "0 s")
    }
}
