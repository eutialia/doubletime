//
//  World.swift
//  doubletimeTests
//

import Foundation
@testable import doubletime

/// The app's real clock on fake edges. Scenarios call what the controls, the menu and Siri call, and
/// assert on what the screens show.
///
/// Faked: the saved preferences (in memory) and the Mac's own time zone. A scenario passes the
/// moment it looks at the clock, so nothing here reads the real time.
@MainActor
final class World {
    private let preferences: InMemoryDefaults
    private(set) var macTimezone: TimeZone
    private(set) var clock: ClockModel!

    /// Launches the app on a Mac in `macTimezone`. `saved` are preferences an earlier run left.
    init(macTimezone: String = "America/Los_Angeles", saved: [String: Any] = [:]) {
        preferences = InMemoryDefaults(saved)
        self.macTimezone = timezone(macTimezone)
        relaunch()
    }

    func relaunch() {
        clock = ClockModel(defaults: preferences, systemTimezone: { [unowned self] in macTimezone })
    }

    /// The user travels, or picks another zone in System Settings.
    func moveMac(to identifier: String) {
        macTimezone = timezone(identifier)
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
    }

    /// What the menu bar shows, as `JST 21 | PDT 05 :00`.
    func menuBar(at date: Date = reference) -> String {
        let glyph = clock.glyph(at: date)
        return "\(glyph.secondary.label) \(glyph.secondary.hour) | \(glyph.primary.label) \(glyph.primary.hour) :\(glyph.minute)"
    }

    /// Searches the zone picker and picks the row whose identifier is `identifier`. False when the
    /// search does not list it.
    func pick(_ identifier: String, searching query: String, isPrimary: Bool) -> Bool {
        guard TimezoneSearch.filteredOptions(matching: query).contains(where: { $0.id == identifier }) else { return false }
        clock.commitZone(identifier: identifier, isPrimary: isPrimary)
        return true
    }
}
