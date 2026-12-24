//
//  ClockApp.swift
//  doubletimeUITests
//

import XCTest

/// The real app, launched on a Mac in Dubai. The scheme builds it under its own bundle
/// identifier, so a test never touches the installed clock or its settings.
@MainActor
struct ClockApp {
    let app = XCUIApplication()

    private static let settings = [
        "onboardingCompleted": "YES",
        "secondaryTimezoneIdentifier": "Asia/Tokyo",
        "primaryTimezoneIdentifier": "",
        "secondaryLabelOverride": "",
        "primaryLabelOverride": "",
        "hour12": "NO",
        "glyphVariant": "arc",
        "blinkColon": "NO",
    ]

    /// Launches with every setting stated. Launch arguments win over saved preferences, so what an
    /// earlier test saved does not matter.
    func launch(onboarded: Bool = true, second: String = "Asia/Tokyo") {
        launch(Self.settings.merging([
            "onboardingCompleted": onboarded ? "YES" : "NO", "secondaryTimezoneIdentifier": second,
        ]) { $1 })
    }

    /// Quits and launches again, reading `key` from what the last run saved.
    func relaunch(readingSaved key: String) {
        app.terminate()
        launch(Self.settings.filter { $0.key != key })
    }

    private func launch(_ settings: [String: String]) {
        app.launchArguments = settings.flatMap { ["-\($0.key)", $0.value] }
        app.launchEnvironment["TZ"] = "Asia/Dubai"
        app.launch()
    }

    var clock: XCUIElement { app.statusItems.firstMatch }
    var welcome: XCUIElement { app.windows["Welcome to Doubletime"] }
    var settings: XCUIElement { app.windows["com_apple_SwiftUI_Settings_window"] }

    /// XCUITest activates the app right before it clicks. The app has no window then, so macOS may
    /// hand focus back to the app that was in front, and that closes the menu as it opens. Clicking
    /// by hand activates nothing, so only a test needs the second click.
    func openMenu() {
        clock.click()
        if !menuIsOpen { clock.click() }
        XCTAssertTrue(menuIsOpen, "the menu does not open")
    }

    /// A closed menu still has its items, but no size.
    private var menuIsOpen: Bool { clock.menus.firstMatch.frame.height > 0 }

    /// The spoken text of the menu's zone rows, mine first.
    var menuRows: [String] {
        clock.menuItems.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS ', '"))
            .allElementsBoundByIndex.map(\.label)
    }

    func chooseFromMenu(_ title: String) {
        openMenu()
        clock.menuItems[title].click()
    }

    func movePointerAway() {
        clock.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 12)).hover()
    }

    /// Waits for the clock's own pixels to match `picture`, or to stop matching it.
    func waitForPicture(_ matches: Bool, _ picture: Data) -> Bool {
        let deadline = Date.now.addingTimeInterval(5)
        while Date.now < deadline {
            if (self.picture == picture) == matches { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.1))
        }
        return false
    }

    var picture: Data { clock.screenshot().pngRepresentation }

    /// Waits for the clock to say `cells`, followed by the minute it is now.
    func waitForClock(_ cells: (Date) -> String, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date.now.addingTimeInterval(5)
        while Date.now < deadline {
            if clock.label == cells(.now) { return }
            RunLoop.current.run(until: .now.addingTimeInterval(0.1))
        }
        XCTAssertEqual(clock.label, cells(.now), file: file, line: line)
    }
}

/// The time at a fixed distance from UTC, by arithmetic. None of the zones these tests use change
/// their clocks.
func time(_ minutesFromUTC: Int, at date: Date) -> (hour: String, minute: String) {
    let minutes = (Int(date.timeIntervalSince1970) / 60 + minutesFromUTC) % 1440
    func pad(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
    return (pad(minutes / 60), pad(minutes % 60))
}

let tokyo = 540, kolkata = 330, dubai = 240
