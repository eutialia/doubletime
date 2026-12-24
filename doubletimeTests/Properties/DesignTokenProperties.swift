//
//  DesignTokenProperties.swift
//  doubletimeTests
//

import AppKit
import SwiftUI
import Testing
@testable import doubletime

@MainActor
struct DesignTokenProperties {
    private func resolved(_ color: Color, _ scheme: ColorScheme) -> Color.Resolved {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        return color.resolve(in: environment)
    }

    /// Fill contrast is the only thing that tells the two cells apart.
    @Test("The primary cell is always clearly brighter than the secondary",
          arguments: [ClockModel.Period?.none, .am, .pm], [ColorScheme.light, .dark])
    func primaryCellIsBrighter(period: ClockModel.Period?, scheme: ColorScheme) {
        let primary = resolved(DesignTokens.chipFill(isPrimary: true, period: period, colorScheme: scheme), scheme)
        let secondary = resolved(DesignTokens.chipFill(isPrimary: false, period: period, colorScheme: scheme), scheme)
        #expect(primary.opacity > secondary.opacity * 2)
    }

    /// 12-hour mode has no AM/PM text, so the hue carries it.
    @Test("AM is warm and PM is cool, on the cells and on the swapped minute", arguments: [ColorScheme.light, .dark])
    func periodsHaveOppositeHues(scheme: ColorScheme) {
        func isWarm(_ color: Color) -> Bool {
            let channels = resolved(color, scheme)
            return channels.red > channels.blue
        }
        for isPrimary in [true, false] {
            #expect(isWarm(DesignTokens.chipFill(isPrimary: isPrimary, period: .am, colorScheme: scheme)))
            #expect(isWarm(DesignTokens.chipFill(isPrimary: isPrimary, period: .pm, colorScheme: scheme)) == false)
        }
        #expect(isWarm(DesignTokens.minuteSwapInk(period: .am, colorScheme: scheme)))
        #expect(isWarm(DesignTokens.minuteSwapInk(period: .pm, colorScheme: scheme)) == false)
    }
}
