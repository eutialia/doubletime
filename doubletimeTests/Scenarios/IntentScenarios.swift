//
//  IntentScenarios.swift
//  doubletimeTests
//

import Foundation
import Testing
@testable import doubletime

/// Runs each action the way Siri and Shortcuts do: a fresh intent with its parameters and clock
/// filled in, then `perform()`.
@MainActor
struct IntentScenarios {
    private let world = World()

    private func zone(_ id: String) async throws -> TimezoneOption {
        try #require(await ZoneQuery().entities(for: [id]).first)
    }

    @Test("Set Second Zone changes the second zone and leaves mine alone")
    func setSecondZone() async throws {
        let intent = SetSecondaryZoneIntent()
        intent.clock = world.clock
        intent.zone = try await zone("Asia/Kolkata")
        _ = try await intent.perform()
        #expect(world.menuBar() == "IST 17 | PDT 05 :00")
    }

    @Test("Set Primary Zone pins my zone, and Follow System Time Zone lets it follow the Mac again")
    func setPrimaryThenFollow() async throws {
        let intent = SetPrimaryZoneIntent()
        intent.clock = world.clock
        intent.zone = try await zone("Europe/Paris")
        _ = try await intent.perform()
        #expect(world.menuBar() == "JST 21 | CEST 14 :00")

        let follow = FollowSystemZoneIntent()
        follow.clock = world.clock
        _ = try await follow.perform()
        #expect(world.menuBar() == "JST 21 | PDT 05 :00")
    }

    @Test("Set Hour Format switches the digits", arguments: [
        (HourFormat.twelveHour, "JST 09 | PDT 05 :00"),
        (.twentyFourHour, "JST 21 | PDT 05 :00"),
    ])
    func setHourFormat(format: HourFormat, menuBar: String) async throws {
        world.clock.hour12 = format == .twentyFourHour
        let intent = SetHourFormatIntent()
        intent.clock = world.clock
        intent.format = format
        _ = try await intent.perform()
        #expect(world.menuBar() == menuBar)
    }

    @Test("A shortcut that saved a zone this Mac does not list is asked for the zone again")
    func unknownSavedZone() async throws {
        let found = try await ZoneQuery().entities(for: ["Asia/Tokyo", "Mars/Olympus_Mons", "Asia/Calcutta"])
        #expect(found.map(\.id) == ["Asia/Tokyo", "Asia/Calcutta"])
    }

    @Test("Shortcuts finds zones with the same search the picker uses")
    func searchFromShortcuts() async throws {
        let found = try await ZoneQuery().entities(matching: "kolkata")
        #expect(found.map(\.id) == ["Asia/Kolkata"])
    }
}
