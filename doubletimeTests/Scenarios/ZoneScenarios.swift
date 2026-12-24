//
//  ZoneScenarios.swift
//  doubletimeTests
//

import Foundation
import Observation
import os
import Testing
@testable import doubletime

/// `reference` is 12:00 UTC on 20 April 2026: 21:00 in Tokyo, 05:00 in Los Angeles.
@MainActor
struct ZoneScenarios {
    @Test("On a first launch the clock shows Tokyo beside the Mac's own zone, in 24-hour digits")
    func firstLaunch() {
        let world = World()
        #expect(world.menuBar() == "JST 21 | PDT 05 :00")
        #expect(world.clock.zoneTitle(isPrimary: true, at: reference) == "System (PDT)")
        #expect(world.clock.zoneTitle(isPrimary: false, at: reference) == "Tokyo (JST)")
        #expect(world.clock.variant == .arc)
        #expect(world.clock.blinkColon == false)
    }

    @Test("When I search for a city and pick it, the clock shows that zone", arguments: [
        ("kolkata", "Asia/Kolkata", "IST 17 | PDT 05 :00", "Kolkata (IST)"),
        ("Calcutta", "Asia/Calcutta", "CAL 17 | PDT 05 :00", "Calcutta (CAL)"),
        ("sao paulo", "America/Sao_Paulo", "BRT 09 | PDT 05 :00", "Sao Paulo (BRT)"),
        ("europe/zur", "Europe/Zurich", "ZUR 14 | PDT 05 :00", "Zurich (ZUR)"),
        ("utc", "GMT", "GMT 12 | PDT 05 :00", "GMT (GMT)"),
        ("jst", "Asia/Tokyo", "JST 21 | PDT 05 :00", "Tokyo (JST)"),
        ("nzst", "Pacific/Auckland", "NZST 00 | PDT 05 :00", "Auckland (NZST)"),
    ])
    func searchAndPick(query: String, identifier: String, menuBar: String, title: String) {
        let world = World()
        #expect(world.pick(identifier, searching: query, isPrimary: false))
        #expect(world.menuBar() == menuBar)
        #expect(world.clock.zoneTitle(isPrimary: false, at: reference) == title)
    }

    @Test("The search offers System only for the primary city, and only while the query could mean it", arguments: [
        ("", true), ("sys", true), ("Auto", true), ("system auto", true), ("tokyo", false),
    ])
    func systemRow(query: String, offered: Bool) {
        #expect(TimezoneSearch.showsSystemRow(includeSystemRow: true, matching: query) == offered)
        #expect(TimezoneSearch.showsSystemRow(includeSystemRow: false, matching: query) == false)
    }

    @Test("When I pin the primary city, the clock stops following the Mac, and picking System follows it again")
    func pinAndUnpin() {
        let world = World()
        world.clock.commitZone(identifier: "Europe/Paris", isPrimary: true)
        #expect(world.menuBar() == "JST 21 | CEST 14 :00")
        #expect(world.clock.zoneTitle(isPrimary: true, at: reference) == "Paris (CEST)")

        world.moveMac(to: "America/New_York")
        #expect(world.menuBar() == "JST 21 | CEST 14 :00")

        world.clock.commitZone(identifier: nil, isPrimary: true)
        #expect(world.menuBar() == "JST 21 | EDT 08 :00")
        #expect(world.clock.zoneTitle(isPrimary: true, at: reference) == "System (EDT)")
    }

    @Test("When the Mac's time zone changes, the clock and the zone button redraw at once")
    func macMoves() {
        let world = World()
        let redraws = OSAllocatedUnfairLock(initialState: [String]())
        withObservationTracking {
            _ = world.menuBar()
        } onChange: {
            redraws.withLock { $0.append("clock") }
        }
        withObservationTracking {
            _ = world.clock.zoneTitle(isPrimary: true, at: reference)
        } onChange: {
            redraws.withLock { $0.append("button") }
        }

        world.moveMac(to: "Asia/Kathmandu")

        #expect(redraws.withLock(\.self).sorted() == ["button", "clock"])
        #expect(world.menuBar() == "JST 21 | KAT 17 :45")
        #expect(world.clock.zoneTitle(isPrimary: true, at: reference) == "System (KAT)")
    }

    @Test("Each zone's code is the one in use there that day, in winter and in summer", arguments: [
        ("Europe/London", "GMT", "BST"),
        ("Europe/Paris", "CET", "CEST"),
        ("Europe/Lisbon", "WET", "WEST"),
        ("Europe/Athens", "EET", "EEST"),
        ("Europe/Moscow", "MSK", "MSK"),
        ("America/New_York", "EST", "EDT"),
        ("America/St_Johns", "NST", "NDT"),
        ("America/Sao_Paulo", "BRT", "BRT"),
        ("Asia/Tokyo", "JST", "JST"),
        // South of the equator January is summer.
        ("Pacific/Auckland", "NZDT", "NZST"),
        ("America/Santiago", "CLST", "CLT"),
        // No code in the system's table: the city's first letters.
        ("Asia/Kathmandu", "KAT", "KAT"),
        ("America/El_Salvador", "CST", "CST"),
        ("Asia/Ho_Chi_Minh", "HOC", "HOC"),
        ("America/La_Paz", "LAP", "LAP"),
    ])
    func seasonalCodes(identifier: String, january: String, july: String) {
        let world = World()
        world.clock.commitZone(identifier: identifier, isPrimary: false)
        #expect(world.clock.glyph(at: utcInstant(month: 1, day: 15, hour: 12)).secondary.label == january)
        #expect(world.clock.glyph(at: utcInstant(month: 7, day: 15, hour: 12)).secondary.label == july)
    }
}
