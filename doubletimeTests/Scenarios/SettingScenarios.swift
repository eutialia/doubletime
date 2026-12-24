//
//  SettingScenarios.swift
//  doubletimeTests
//

import Foundation
import Testing
@testable import doubletime

@MainActor
struct SettingScenarios {
    @Test("When I type a label, that cell shows it in capitals without symbols, and emptying the field brings the zone's code back",
          arguments: [true, false])
    func typedLabel(isPrimary: Bool) {
        let world = World()
        func label() -> String { world.clock.label(isPrimary: isPrimary, at: reference) }
        let derived = label()

        world.clock.typeLabel("n.y.c!", isPrimary: isPrimary, at: reference)
        #expect(label() == "NYC")
        #expect(world.clock.label(isPrimary: !isPrimary, at: reference) == (isPrimary ? "JST" : "PDT"))
        #expect(world.menuBar().contains("NYC"))
        #expect(world.clock.zoneTitle(isPrimary: isPrimary, at: reference).hasSuffix("(NYC)"))

        world.clock.typeLabel("office", isPrimary: isPrimary, at: reference)
        #expect(label() == "OFFIC")

        world.clock.typeLabel("", isPrimary: isPrimary, at: reference)
        #expect(label() == derived)
    }

    @Test("Leaving a label field without typing saves nothing, so the label still follows the season and the Mac")
    func untouchedLabelField() {
        let world = World(macTimezone: "Europe/Paris")
        // SwiftUI writes a text field's own text back when the user leaves it.
        world.clock.typeLabel("CEST", isPrimary: true, at: reference)
        #expect(world.clock.label(isPrimary: true, at: utcInstant(month: 1, day: 15, hour: 12)) == "CET")
        world.moveMac(to: "Asia/Tokyo")
        #expect(world.menuBar() == "JST 21 | JST 21 :00")
    }

    @Test("Picking another city drops my label, and picking the same city again keeps it")
    func labelAcrossPicks() {
        let world = World()
        world.clock.typeLabel("HOME", isPrimary: true, at: reference)
        world.clock.typeLabel("WORK", isPrimary: false, at: reference)

        world.clock.commitZone(identifier: nil, isPrimary: true)
        world.clock.commitZone(identifier: "Asia/Tokyo", isPrimary: false)
        #expect(world.menuBar() == "WORK 21 | HOME 05 :00")

        world.clock.commitZone(identifier: "Asia/Seoul", isPrimary: false)
        #expect(world.menuBar() == "KST 21 | HOME 05 :00")
        world.clock.commitZone(identifier: "America/New_York", isPrimary: true)
        #expect(world.menuBar() == "KST 21 | EDT 08 :00")
    }

    @Test("In 12-hour mode each cell shows a 12-hour hour and knows its own half of the day")
    func twelveHour() {
        let world = World()
        #expect(world.clock.glyph(at: reference).primary.period == nil)

        world.clock.hour12 = true
        let glyph = world.clock.glyph(at: reference)
        #expect(world.menuBar() == "JST 09 | PDT 05 :00")
        #expect(glyph.secondary.period == .pm)
        #expect(glyph.primary.period == .am)
    }

    @Test("VoiceOver hears both zones and the minute, with AM and PM in 12-hour mode")
    func spokenClock() {
        let world = World()
        #expect(world.clock.glyph(at: reference).spoken == "JST 21, PDT 05 00")
        world.clock.hour12 = true
        #expect(world.clock.glyph(at: reference).spoken == "JST 09 PM, PDT 05 AM 00")
    }

    @Test("Every setting is still there after a relaunch, and a setting I took back stays gone")
    func relaunch() {
        let world = World()
        world.clock.commitZone(identifier: "Europe/Paris", isPrimary: true)
        world.clock.commitZone(identifier: "Asia/Kolkata", isPrimary: false)
        world.clock.typeLabel("HOME", isPrimary: true, at: reference)
        world.clock.typeLabel("WORK", isPrimary: false, at: reference)
        world.clock.hour12 = true
        world.clock.variant = .segmented
        world.clock.blinkColon = true

        world.relaunch()
        #expect(world.menuBar() == "WORK 05 | HOME 02 :00")
        #expect(world.clock.zoneTitle(isPrimary: true, at: reference) == "Paris (HOME)")
        #expect(world.clock.zoneTitle(isPrimary: false, at: reference) == "Kolkata (WORK)")
        #expect(world.clock.variant == .segmented)
        #expect(world.clock.blinkColon)

        world.clock.commitZone(identifier: nil, isPrimary: true)
        world.clock.typeLabel("", isPrimary: false, at: reference)
        world.relaunch()
        #expect(world.menuBar() == "IST 05 | PDT 05 :00")
        #expect(world.clock.primaryIsSystem)
    }

    @Test("Saved zones this Mac no longer knows fall back to Tokyo and to the Mac's zone")
    func retiredZones() {
        let world = World(saved: [
            ClockModel.secondaryTimezoneKey: "Not/AZone", ClockModel.primaryTimezoneKey: "Not/AZone",
        ])
        #expect(world.menuBar() == "JST 21 | PDT 05 :00")
        #expect(world.clock.zoneTitle(isPrimary: true, at: reference) == "System (PDT)")
    }

    @Test("Labels saved by a version that did not clean them up are cleaned when shown")
    func uncleanSavedLabels() {
        let world = World(saved: [ClockModel.secondaryLabelKey: "Tokyo Office", ClockModel.primaryLabelKey: "  "])
        #expect(world.menuBar() == "TOKYO 21 | PDT 05 :00")
    }
}
