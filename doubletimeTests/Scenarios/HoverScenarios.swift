//
//  HoverScenarios.swift
//  doubletimeTests
//

import AppKit
import Testing
@testable import doubletime

@MainActor
struct HoverScenarios {
    @Test("Pointing at the clock shows the second zone's minute when the zones are part of an hour apart, and leaving brings mine back")
    func hoverSwapsTheMinute() {
        let world = World()
        world.clock.commitZone(identifier: "Asia/Kathmandu", isPrimary: false)
        #expect(world.menuBar() == "KAT 17 | PDT 05 :00")

        world.clock.pointerIsOverStatusItem = true
        #expect(world.menuBar() == "KAT 17 | PDT 05 :45")
        #expect(world.clock.glyph(at: reference).showsSecondaryMinute)

        world.clock.pointerIsOverStatusItem = false
        #expect(world.menuBar() == "KAT 17 | PDT 05 :00")
    }

    @Test("Opening the menu brings my minute back, and it stays while the pointer moves behind the menu")
    func menuEndsTheSwap() {
        let world = World()
        world.clock.commitZone(identifier: "Asia/Kathmandu", isPrimary: false)
        world.clock.pointerIsOverStatusItem = true
        let menu = StatusMenuController(clock: world.clock, onClose: {}, onSettings: {}, onQuit: {})

        menu.menuWillOpen(menu.menu)
        #expect(world.menuBar() == "KAT 17 | PDT 05 :00")
        world.clock.pointerIsOverStatusItem = false
        world.clock.pointerIsOverStatusItem = true
        #expect(world.menuBar() == "KAT 17 | PDT 05 :00")

        menu.menuDidClose(menu.menu)
        #expect(world.menuBar() == "KAT 17 | PDT 05 :45")
    }
}
