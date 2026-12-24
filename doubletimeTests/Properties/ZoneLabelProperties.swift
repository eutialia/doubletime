//
//  ZoneLabelProperties.swift
//  doubletimeTests
//

import Foundation
import Testing
@testable import doubletime

struct ZoneLabelProperties {
    @Test("A typed label keeps its first five letters and digits, in capitals, and cleaning it twice changes nothing")
    func typedLabelsAreClean() {
        var random = SeededGenerator(seed: 0x1ABE1)
        let alphabet = Array("abcxyzABCXYZ0189 .!_-éß日🕐İ\n")
        for _ in 0..<5000 {
            let typed = String((0..<Int.random(in: 0...12, using: &random)).map { _ in alphabet.randomElement(using: &random)! })
            let kept = typed.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
            let label = ClockModel.sanitizedLabel(typed)
            // Decomposed accents may leave their base letter, so this compares only plain input.
            if typed.allSatisfy(\.isASCII) {
                #expect(label == (kept.isEmpty ? nil : String(kept.prefix(5))), "\(typed)")
            }
            #expect(label.map { (1...5).contains($0.count) && $0.allSatisfy(\.isASCII) } ?? true, "\(typed)")
            #expect(ClockModel.sanitizedLabel(label) == label, "\(typed)")
        }
    }

    @Test("Every zone has a label that fits the clock, whatever the season")
    func everyZoneHasALabel() {
        var random = SeededGenerator(seed: 0x2ABE1)
        for zone in allZones {
            for date in instants(for: zone, using: &random) {
                let label = ClockModel.defaultLabel(for: zone, at: date)
                #expect(label.count >= 2 && ClockModel.sanitizedLabel(label) == label, "\(zone.identifier): \(label)")
            }
        }
    }

    @Test("A zone the system has a summer and a winter code for changes label when its clocks change")
    func labelFollowsTheSeason() {
        var random = SeededGenerator(seed: 0x3ABE1)
        var changed: Set<String> = []
        for zone in allZones where ZoneCodes.all(for: zone).count > 1 {
            let date = instants(for: zone, using: &random)[0]
            guard let transition = zone.nextDaylightSavingTimeTransition(after: date) else { continue }
            let before = ClockModel.defaultLabel(for: zone, at: transition.addingTimeInterval(-1))
            let after = ClockModel.defaultLabel(for: zone, at: transition)
            #expect(before != after, "\(zone.identifier) reads \(before) on both sides of \(transition)")
            changed.insert(zone.identifier)
        }
        #expect(changed.isSuperset(of: ["Europe/Paris", "America/New_York", "Pacific/Auckland"]))
    }
}
