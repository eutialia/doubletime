//
//  ZoneSearchProperties.swift
//  doubletimeTests
//

import Foundation
import Testing
@testable import doubletime

struct ZoneSearchProperties {
    @Test("The picker lists every zone the system knows once, by city")
    func tableIsCompleteAndSorted() {
        let ids = TimezoneOption.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(Set(ids).isSuperset(of: TimeZone.knownTimeZoneIdentifiers))
        let cities = TimezoneOption.all.map { $0.city.lowercased() }
        #expect(cities == cities.sorted())
        #expect(TimezoneOption.all.allSatisfy { !$0.city.isEmpty && !$0.city.contains(where: "_/".contains) })
    }

    @Test("A zone is found by its city, by its identifier and by the codes in use there, summer and winter")
    func everyZoneIsFindable() {
        let now = Date.now
        for option in TimezoneOption.all {
            let seasons = [now, option.timezone.nextDaylightSavingTimeTransition(after: now)].compactMap(\.self)
            let codes = seasons.compactMap { ZoneCodes.current(for: option.timezone, at: $0) }
            for query in [option.city, option.city.lowercased(), option.id] + codes {
                #expect(TimezoneSearch.filteredOptions(matching: query).contains(option),
                        "\(query) does not find \(option.id)")
            }
        }
    }

    @Test("A longer query never brings back a zone a shorter one ruled out, and the order stays")
    func typingNarrows() {
        for query in ["", "s", "sa", "san", "san ", "san f", "san francisco"].adjacentPairs {
            let wide = TimezoneSearch.filteredOptions(matching: query.0)
            let narrow = TimezoneSearch.filteredOptions(matching: query.1)
            #expect(narrow == wide.filter(narrow.contains))
        }
        #expect(TimezoneSearch.filteredOptions(matching: "") == TimezoneOption.all)
    }
}

private extension Array {
    var adjacentPairs: [(Element, Element)] { Array<(Element, Element)>(zip(self, dropFirst())) }
}
