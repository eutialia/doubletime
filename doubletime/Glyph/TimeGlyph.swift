//
//  TimeGlyph.swift
//  doubletime
//

import SwiftUI

/// The menu bar glyph: [secondary HourCell][primary HourCell][trailing :mm].
///
/// The trailing `:mm` is the primary minute; while `hovered` over a sub-hour
/// pair it rolls to the SECONDARY minute in the secondary tone's ink (see
/// TrailingMinute) — gated on the same predicate that draws the indicator, so
/// whole-hour pairs make hover a no-op. The primary cell shows no indicator;
/// the secondary cell shows an arc/segmented indicator encoding the signed
/// sub-hour offset between the two zones. In 12-hour mode each cell tints by
/// ITS OWN period (warm amber = AM, cool indigo = PM) and shows hh12 digits.
struct TimeGlyph: View {
    let reading: GlyphReading
    var variant: GlyphVariant = .arc
    var blinkColon: Bool = false

    var body: some View {
        // .center: digits are centered inside the 16pt cells and the 10pt
        // trailing :mm centers against them (web uses flex align center).
        HStack(alignment: .center, spacing: DesignTokens.glyphSpacing) {
            HourCell(label: reading.secondary.label, hour: reading.secondary.hour,
                     fraction: reading.sweepFraction, clockwise: reading.sweepsClockwise,
                     variant: variant, tone: .secondary, period: reading.secondary.period)
            HourCell(label: reading.primary.label, hour: reading.primary.hour,
                     fraction: 0, tone: .primary, period: reading.primary.period)
            // One always-present Text that content-transitions when the minute
            // changes, which the menu bar's replica windows need.
            TrailingMinute(minute: reading.minute, blink: blinkColon,
                           swapped: reading.showsSecondaryMinute,
                           rollsUp: reading.sweepsClockwise, secondaryPeriod: reading.secondary.period)
                .padding(.leading, DesignTokens.trailingMinuteLeadingOffset)
        }
        .padding(.horizontal, DesignTokens.glyphHorizontalPadding)
    }
}
