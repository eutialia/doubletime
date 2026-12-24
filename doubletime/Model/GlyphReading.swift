//
//  GlyphReading.swift
//  doubletime
//

import Foundation

/// What the menu bar clock reads at one instant: every string and state the glyph draws. A plain
/// value, so the status item and the Settings examples show the same clock.
nonisolated struct GlyphReading: Equatable {
    struct Zone {
        let label: String
        let timezone: TimeZone
    }

    struct Cell: Equatable {
        let label: String
        let hour: String
        /// nil in 24-hour mode.
        let period: ClockModel.Period?
    }

    let secondary: Cell
    let primary: Cell
    /// The trailing `:mm`. The primary's minute, or the secondary's while `showsSecondaryMinute`.
    let minute: String
    /// Hovering swaps the minute only when the zones' minutes differ, which is also when the
    /// indicator shows.
    let showsSecondaryMinute: Bool
    /// The sub-hour offset as a fraction of an hour. 0 draws no indicator.
    let sweepFraction: Double
    /// The secondary zone is ahead of the primary.
    let sweepsClockwise: Bool
    /// What VoiceOver says for the clock. It always speaks the primary minute, hovered or not.
    let spoken: String

    init(secondary: Zone, primary: Zone, hour12: Bool, hovered: Bool, at date: Date) {
        func cell(_ zone: Zone) -> Cell {
            Cell(
                label: zone.label,
                hour: ClockModel.hour(for: zone.timezone, at: date, hour12: hour12),
                period: hour12 ? ClockModel.period(for: zone.timezone, at: date) : nil
            )
        }
        let sweep = ClockModel.anchoredSweep(secondary: secondary.timezone, primary: primary.timezone, at: date)
        let primaryMinute = ClockModel.minute(for: primary.timezone, at: date)

        self.secondary = cell(secondary)
        self.primary = cell(primary)
        sweepFraction = sweep.fraction
        sweepsClockwise = sweep.clockwise
        showsSecondaryMinute = hovered && sweep.fraction > 0
        minute = showsSecondaryMinute ? ClockModel.minute(for: secondary.timezone, at: date) : primaryMinute
        spoken = "\(self.secondary.spoken), \(self.primary.spoken) \(primaryMinute)"
    }
}

private nonisolated extension GlyphReading.Cell {
    var spoken: String {
        switch period {
        case .am: "\(label) \(hour) AM"
        case .pm: "\(label) \(hour) PM"
        case nil: "\(label) \(hour)"
        }
    }
}
