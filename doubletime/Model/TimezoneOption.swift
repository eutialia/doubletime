//
//  TimezoneOption.swift
//  doubletime
//

import Foundation

/// One row of the zone picker: an IANA zone with the strings the row is
/// searched and sorted by, precomputed once. `nonisolated` — a pure value type
/// and an immutable table, so the search logic over it can run (and be tested)
/// off the main actor, like ClockModel's pure statics.
nonisolated struct TimezoneOption: Identifiable, Hashable, Sendable {
    let id: String
    let city: String
    /// Every code the zone shows across the year, with the system's own abbreviations ("GMT+9").
    let abbreviations: [String]
    let timezone: TimeZone

    static let all: [TimezoneOption] = {
        let now = Date.now
        // The system lists India only under its old name, Asia/Calcutta. Other renamed cities
        // (Kyiv, Yangon, Kathmandu) it lists under both.
        return Set(TimeZone.knownTimeZoneIdentifiers + ["Asia/Kolkata"]).compactMap { id -> TimezoneOption? in
            guard let tz = TimeZone(identifier: id) else { return nil }
            let seasons = [now, tz.nextDaylightSavingTimeTransition(after: now)].compactMap(\.self)
            return TimezoneOption(
                id: id,
                city: ClockModel.cityName(from: tz),
                abbreviations: ZoneCodes.all(for: tz) + seasons.compactMap(tz.abbreviation(for:)),
                timezone: tz
            )
        }
        .sorted { ($0.city.lowercased(), $0.id) < ($1.city.lowercased(), $1.id) }
    }()

    /// The row for an IANA id, if this Mac's table lists it. Stricter than
    /// `TimeZone(identifier:)`: tzdata accepts aliases the table omits, such as
    /// "Asia/Saigon" next to the listed "Asia/Ho_Chi_Minh".
    static func option(id: String) -> TimezoneOption? {
        all.first { $0.id == id }
    }
}
