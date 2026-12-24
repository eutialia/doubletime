//
//  MenuScenarios.swift
//  doubletimeTests
//

import AppKit
import Testing
@testable import doubletime

/// The two zone rows of the dropdown, as read when it opens.
@MainActor
struct MenuScenarios {
    @Test("The menu shows each zone's city, time and date, and how far ahead the second one is")
    func rows() {
        let world = World()
        world.clock.commitZone(identifier: "Pacific/Auckland", isPrimary: false)
        let menu = StatusMenuZone.rows(from: world.clock, at: reference)

        #expect(menu.primary.code == "PDT")
        #expect(menu.primary.city == "Los Angeles")
        #expect(menu.primary.time == "05:00")
        #expect(menu.primary.caption == "Mon 20 Apr")
        #expect(menu.primary.offset == nil)
        #expect(menu.primary.isPrimary)

        #expect(menu.secondary.code == "NZST")
        #expect(menu.secondary.city == "Auckland")
        #expect(menu.secondary.time == "00:00")
        #expect(menu.secondary.caption == "Tue 21 Apr")
        #expect(menu.secondary.offset == "+19:00  +1d")
        #expect(menu.secondary.isPrimary == false)
    }

    @Test("The menu offers Settings on Command-comma and Quit on Command-Q")
    func shortcuts() {
        let world = World()
        let menu = StatusMenuController(clock: world.clock, onClose: {}, onSettings: {}, onQuit: {}).menu
        #expect(menu.items.suffix(2).map { [$0.title, $0.keyEquivalent] } == [["Settings…", ","], ["Quit Doubletime", "q"]])
    }

    @Test("A second zone behind mine shows a minus, and the day only when it differs", arguments: [
        ("Pacific/Honolulu", "\u{2212}20:00  \u{2212}1d", 8),
        ("Asia/Kolkata", "\u{2212}4:30", 12),
        ("Asia/Tokyo", "\u{2212}1:00", 12),
    ])
    func behind(identifier: String, offset: String, utcHour: Int) {
        let world = World(macTimezone: "Pacific/Port_Moresby")
        world.clock.commitZone(identifier: identifier, isPrimary: false)
        let menu = StatusMenuZone.rows(from: world.clock, at: utcInstant(month: 4, day: 20, hour: utcHour))
        #expect(menu.secondary.offset == offset)
    }

    @Test("In 12-hour mode the menu writes AM and PM after the date, not on the time")
    func twelveHour() {
        let world = World()
        world.clock.hour12 = true
        let menu = StatusMenuZone.rows(from: world.clock, at: reference)
        #expect(menu.primary.time == "05:00")
        #expect(menu.primary.caption == "Mon 20 Apr · AM")
        #expect(menu.primary.period == .am)
        #expect(menu.secondary.time == "09:00")
        #expect(menu.secondary.caption == "Mon 20 Apr · PM")
        #expect(menu.secondary.period == .pm)
    }

    @Test("Each row is one spoken sentence, with the offset and the day in words")
    func spokenRows() {
        let world = World()
        world.clock.commitZone(identifier: "Pacific/Auckland", isPrimary: false)
        world.clock.hour12 = true
        let menu = StatusMenuZone.rows(from: world.clock, at: reference)
        #expect(menu.primary.accessibilityLabel == "Los Angeles, PDT, 05:00, AM, Mon 20 Apr")
        #expect(menu.secondary.accessibilityLabel
                == "Auckland, NZST, 12:00, AM, Tue 21 Apr, 19 hours ahead, next day")
    }

    @Test("Two zones two dates apart say so")
    func twoDaysApart() {
        let world = World(macTimezone: "Pacific/Midway")
        world.clock.commitZone(identifier: "Pacific/Kiritimati", isPrimary: false)
        let menu = StatusMenuZone.rows(from: world.clock, at: utcInstant(month: 4, day: 20, hour: 10))
        #expect(menu.secondary.offset == "+25:00  +2d")
        #expect(menu.secondary.accessibilityLabel.hasSuffix("2 days later"))
    }
}
