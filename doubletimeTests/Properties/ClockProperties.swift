//
//  ClockProperties.swift
//  doubletimeTests
//

import Foundation
import Testing
@testable import doubletime

/// The clock's arithmetic, over every zone the picker offers. The expected values come from the
/// zone's UTC offset and integer division, not from the calendar and formatters the app uses.
struct ClockProperties {
    @Test("A zone's time is its wall clock, in 24-hour and 12-hour digits")
    func timeIsTheWallClock() {
        var random = SeededGenerator(seed: 0xC10C)
        for zone in allZones {
            for date in instants(for: zone, using: &random) {
                let minutes = (wallSeconds(zone, date) / 60) % 1440
                let (hour, minute) = (minutes / 60, minutes % 60)

                let day = ClockModel.time(for: zone, at: date, hour12: false).split(separator: ":")
                #expect(day.map(\.count) == [2, 2] && day.compactMap { Int($0) } == [hour, minute],
                        "\(zone.identifier) \(date): \(day)")

                let half = ClockModel.time(for: zone, at: date, hour12: true).split(separator: ":")
                let period = ClockModel.period(for: zone, at: date)
                #expect(half.map(\.count) == [2, 2]
                        && half.compactMap { Int($0) } == [hour % 12 == 0 ? 12 : hour % 12, minute],
                        "\(zone.identifier) \(date): \(half)")
                #expect(period == (hour < 12 ? .am : .pm), "\(zone.identifier) \(date)")
            }
        }
    }

    @Test("A zone's date is its own calendar day, weekday and month in English")
    func dateIsTheZonesDay() {
        var random = SeededGenerator(seed: 0xDA7E)
        let weekdays = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed"]  // 1970-01-01 was a Thursday
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        for zone in allZones {
            for date in instants(for: zone, using: &random) {
                let wall = wallSeconds(zone, date)
                let parts = utc.dateComponents([.month, .day], from: Date(timeIntervalSince1970: TimeInterval(wall)))
                let words = ClockModel.dateLabel(for: zone, at: date).split(separator: " ").map(String.init)
                #expect(words.count == 3)
                #expect(words.first == weekdays[(wall / 86_400) % 7], "\(zone.identifier) \(date): \(words)")
                #expect(words.dropFirst().first.flatMap { Int($0) } == parts.day, "\(zone.identifier) \(date): \(words)")
                #expect(words.last == months[parts.month! - 1], "\(zone.identifier) \(date): \(words)")
            }
        }
    }

    @Test("The day difference between two zones is how many midnights lie between their wall clocks")
    func dayDeltaCountsMidnights() {
        var random = SeededGenerator(seed: 0xDE17A)
        var seen: Set<Int> = []
        for _ in 0..<4000 {
            let (a, b) = (allZones.randomElement(using: &random)!, allZones.randomElement(using: &random)!)
            for date in instants(for: a, using: &random) {
                let delta = ClockModel.dayDelta(from: a, to: b, at: date)
                #expect(delta == wallSeconds(a, date) / 86_400 - wallSeconds(b, date) / 86_400,
                        "\(a.identifier) from \(b.identifier) at \(date)")
                seen.insert(delta)
            }
        }
        // Kiritimati is 25 hours ahead of Midway, so two days apart is reachable.
        #expect(seen.isSuperset(of: [-1, 0, 1]))
    }

    @Test("The offset captions read back as the offset they were made from")
    func offsetCaptionsReadBack() throws {
        for minutes in -1500...1500 {
            let exact = ClockModel.offsetCaption(minutes: minutes, style: .exact)
            let match = try #require(exact.wholeMatch(of: /([+\u{2212}])(\d+):(\d\d)/), "\(minutes) → \(exact)")
            let magnitude = Int(match.output.2)! * 60 + Int(match.output.3)!
            #expect((match.output.1 == "+" ? magnitude : -magnitude) == minutes, "\(minutes) → \(exact)")
            #expect(Int(match.output.3)! < 60)

            // The picker's shorter form: "same" at zero, no minutes on a whole hour.
            let terse = ClockModel.offsetCaption(minutes: minutes, style: .terse)
            let expected = minutes == 0 ? "same" : minutes % 60 == 0 ? exact.replacing(":00", with: "h") : exact
            #expect(terse == expected, "\(minutes) → \(terse)")
        }
    }

    @Test("The spoken offset reads back as the offset it was made from, and leaves out zero parts")
    func spokenOffsetReadsBack() throws {
        #expect(ClockModel.spokenOffset(minutes: 0) == "same time")
        for minutes in -1500...1500 where minutes != 0 {
            let spoken = ClockModel.spokenOffset(minutes: minutes)
            let match = try #require(
                spoken.wholeMatch(of: /(?:(\d+) hours?)?(?:, )?(?:(\d+) minutes?)? (ahead|behind)/),
                "\(minutes) → \(spoken)"
            )
            let hours = match.output.1.map { Int($0)! }, rest = match.output.2.map { Int($0)! }
            #expect(hours != 0 && rest != 0, "\(spoken)")
            let magnitude = (hours ?? 0) * 60 + (rest ?? 0)
            #expect((match.output.3 == "ahead" ? magnitude : -magnitude) == minutes, "\(minutes) → \(spoken)")
        }
    }

    @Test("The indicator shows the part of an hour between two zones, clockwise when the second is ahead, in whole quarters")
    func sweepIsTheSubHourOffset() {
        var random = SeededGenerator(seed: 0x5EE9)
        for _ in 0..<4000 {
            let (secondary, primary) = (allZones.randomElement(using: &random)!, allZones.randomElement(using: &random)!)
            for date in instants(for: secondary, using: &random) {
                let apart = (wallSeconds(secondary, date) - wallSeconds(primary, date)) / 60
                let sweep = ClockModel.anchoredSweep(secondary: secondary, primary: primary, at: date)
                #expect((sweep.fraction * 60).rounded() == Double(abs(apart) % 60))
                #expect(sweep.clockwise == (apart >= 0))
                #expect(ClockModel.segmentQuarters(fraction: sweep.fraction) * 15 == abs(apart) % 60)
            }
        }
    }

    @Test("Hovering swaps the minute exactly when the two zones' minutes differ, and never changes what is spoken")
    func hoverSwapsOnlyDifferingMinutes() {
        var random = SeededGenerator(seed: 0x404E)
        for _ in 0..<2000 {
            let (a, b) = (allZones.randomElement(using: &random)!, allZones.randomElement(using: &random)!)
            let date = instants(for: a, using: &random)[0]
            func reading(hovered: Bool) -> GlyphReading {
                GlyphReading(secondary: .init(label: "AAA", timezone: a), primary: .init(label: "BBB", timezone: b),
                             hour12: false, hovered: hovered, at: date)
            }
            let (idle, hovered) = (reading(hovered: false), reading(hovered: true))
            #expect(Int(idle.minute) == (wallSeconds(b, date) / 60) % 60)
            #expect(Int(hovered.minute) == (wallSeconds(a, date) / 60) % 60)
            #expect(hovered.showsSecondaryMinute == (idle.minute != hovered.minute))
            #expect(hovered.spoken == idle.spoken)
        }
    }

    @Test("The blinking colon shows for one second and hides for the next")
    func colonAlternates() {
        var random = SeededGenerator(seed: 0xB11C)
        for _ in 0..<500 {
            let second = Double(Int.random(in: 0...4_000_000_000, using: &random))
            let visible = ClockModel.colonVisible(at: Date(timeIntervalSince1970: second))
            #expect(ClockModel.colonVisible(at: Date(timeIntervalSince1970: second + 0.999)) == visible)
            #expect(ClockModel.colonVisible(at: Date(timeIntervalSince1970: second + 1)) != visible)
        }
    }
}
