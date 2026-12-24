//
//  ClockUITests.swift
//  doubletimeUITests
//

import XCTest

/// What only the real app can show: that the menu bar item, its menu, the windows and the saved
/// settings are wired together. The rules behind them are in the scenarios.
@MainActor
final class ClockUITests: XCTestCase {
    private let mac = ClockApp()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        mac.app.terminate()
    }

    /// The clock appears in the menu bar with both times, and is still there after its windows
    /// have had time to come up.
    func testClockAppearsInTheMenuBarAndStays() {
        mac.launch()
        mac.waitForClock { "JST \(time(tokyo, at: $0).hour), GST \(time(dubai, at: $0).hour) \(time(dubai, at: $0).minute)" }
        XCTAssertGreaterThan(mac.clock.frame.width, 50)
        XCTAssertFalse(mac.welcome.exists)
        // The app once died in AppKit's layout loop guard about a second after launch.
        XCTAssertFalse(mac.app.wait(for: .notRunning, timeout: 3))
    }

    /// The menu shows both zones, its Settings item opens Settings, and Quit quits.
    func testMenuShowsZonesOpensSettingsAndQuits() {
        mac.launch()
        mac.openMenu()
        let rows = mac.menuRows
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows[0].hasPrefix("Dubai, GST, "), rows[0])
        XCTAssertTrue(rows[1].hasPrefix("Tokyo, JST, ") && rows[1].contains("5 hours ahead"), rows[1])
        mac.clock.menuItems["Settings…"].click()
        XCTAssertTrue(mac.settings.waitForExistence(timeout: 5))

        mac.chooseFromMenu("Quit Doubletime")
        XCTAssertTrue(mac.app.wait(for: .notRunning, timeout: 5))
    }

    /// Pointing at the clock swaps the minute, and closing the menu with the pointer elsewhere brings
    /// mine back. VoiceOver always hears my minute, so this compares the clock's own pixels.
    func testPointingAtTheClockSwapsTheMinute() {
        _ = CGMainDisplayID()  // XCUITest's screenshot aborts before the first display call.
        mac.launch(second: "Asia/Kathmandu")
        mac.movePointerAway()
        // The whole test has to fit in one minute, or the digits change on their own.
        let second = Calendar.current.component(.second, from: .now)
        if second > 35 { RunLoop.current.run(until: .now.addingTimeInterval(TimeInterval(61 - second))) }
        let idle = mac.picture
        XCTAssertTrue(mac.waitForPicture(true, idle))

        mac.clock.hover()
        XCTAssertTrue(mac.waitForPicture(false, idle), "pointing at the clock changes nothing")
        mac.openMenu()
        mac.movePointerAway()
        mac.app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(mac.waitForPicture(true, idle), "the minute stays swapped after the menu closes")
    }

    /// Picking a city from the search in Settings changes the menu bar clock and its menu, and it
    /// survives a relaunch.
    func testPickingACityChangesTheClock() {
        mac.launch()
        mac.chooseFromMenu("Settings…")
        mac.settings.buttons["Tokyo (JST)"].click()
        let search = mac.app.popovers.textFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        func row(_ identifier: String) -> XCUIElement {
            mac.app.popovers.buttons.matching(NSPredicate(format: "label CONTAINS %@", identifier)).firstMatch
        }
        XCTAssertTrue(row("Asia/Tokyo").isHittable, "the list does not open at the current city")

        // Results start right under the search field, many or one.
        search.click()
        for (query, first) in [("america", "America/Adak"), ("kolkata", "Asia/Kolkata")] {
            search.typeKey("a", modifierFlags: .command)
            search.typeText(query)
            XCTAssertTrue(row(first).waitForExistence(timeout: 5))
            XCTAssertEqual(row(first).frame.minY - search.frame.maxY, 13, accuracy: 10, query)
        }
        let row = row("Asia/Kolkata")
        row.click()

        let expected: (Date) -> String = {
            "IST \(time(kolkata, at: $0).hour), GST \(time(dubai, at: $0).hour) \(time(dubai, at: $0).minute)"
        }
        XCTAssertTrue(mac.settings.buttons["Kolkata (IST)"].waitForExistence(timeout: 5))
        mac.waitForClock(expected)
        mac.openMenu()
        XCTAssertTrue(mac.menuRows.last?.hasPrefix("Kolkata, IST, ") == true, "\(mac.menuRows)")
        mac.relaunch(readingSaved: "secondaryTimezoneIdentifier")
        mac.waitForClock(expected)
    }

    /// Typing a label in Settings changes the menu bar clock, and it survives a relaunch.
    func testTypingALabelChangesTheClock() {
        mac.launch()
        mac.chooseFromMenu("Settings…")
        let field = mac.settings.textFields["Secondary zone code"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText("work\r")

        let expected: (Date) -> String = {
            "WORK \(time(tokyo, at: $0).hour), GST \(time(dubai, at: $0).hour) \(time(dubai, at: $0).minute)"
        }
        mac.waitForClock(expected)
        XCTAssertEqual(field.value as? String, "WORK")
        mac.relaunch(readingSaved: "secondaryLabelOverride")
        mac.waitForClock(expected)
    }

    /// The welcome window shows on the first launch, Done closes it and leaves the clock running,
    /// and it does not come back.
    func testWelcomeWindowShowsOnce() {
        mac.launch(onboarded: false)
        XCTAssertTrue(mac.welcome.waitForExistence(timeout: 5))
        mac.welcome.buttons["Done"].click()
        XCTAssertTrue(mac.welcome.waitForNonExistence(timeout: 5))
        XCTAssertTrue(mac.clock.exists)

        mac.relaunch(readingSaved: "onboardingCompleted")
        XCTAssertTrue(mac.clock.waitForExistence(timeout: 5))
        XCTAssertFalse(mac.welcome.waitForExistence(timeout: 2))
    }
}
