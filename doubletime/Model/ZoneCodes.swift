//
//  ZoneCodes.swift
//  doubletime
//

import Foundation

/// The lettered codes (`JST`, `CET`) the system knows for a zone. `TimeZone.abbreviation(for:)`
/// answers with an offset ("GMT+9") for most zones outside the reader's region, so the codes come
/// from the system's own abbreviation table instead.
nonisolated enum ZoneCodes {
    /// The table's codes that name summer time. It lists `CET` and `CEST` for the same zone and
    /// does not say which is which.
    private static let summer: Set<String> = [
        "ADT", "AKDT", "BRST", "BST", "CDT", "CEST", "CLST", "EDT",
        "EEST", "MDT", "MSD", "NDT", "NZDT", "PDT", "WEST",
    ]

    /// Every code the table lists for a zone. Identifiers are normalized through `TimeZone`, which
    /// files the table's `UTC` entry under the `GMT` zone.
    static func all(for tz: TimeZone) -> [String] {
        byZone[tz.identifier] ?? []
    }

    private static let byZone: [String?: [String]] = Dictionary(
        grouping: TimeZone.abbreviationDictionary.keys.sorted(),
        by: { TimeZone.abbreviationDictionary[$0].flatMap(TimeZone.init(identifier:))?.identifier }
    )

    /// The code in use in the zone at `date`, in summer or winter as the zone has it then.
    static func current(for tz: TimeZone, at date: Date) -> String? {
        if let abbreviation = tz.abbreviation(for: date), abbreviation.allSatisfy(\.isLetter) {
            return abbreviation
        }
        let isSummer = tz.isDaylightSavingTime(for: date)
        return all(for: tz).first { summer.contains($0) == isSummer }
            ?? (tz.secondsFromGMT(for: date) == 0 ? "GMT" : nil)
    }
}
