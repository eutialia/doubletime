//
//  GlyphRendering.swift
//  doubletimeTests
//

import AppKit
import SwiftUI
import Testing
@testable import doubletime

/// What only drawn pixels can show: that the glyph fits the bar macOS clips it to, and that each
/// state it can be in looks different.
struct GlyphRendering {
    @MainActor private func strip(
        secondary: String = "Asia/Kathmandu", hour12: Bool = false,
        variant: GlyphVariant = .arc, hovered: Bool = false
    ) -> some View {
        TimeGlyph(reading: exemplar(secondary: secondary, hour12: hour12, hovered: hovered), variant: variant)
            .statusItemStrip()
    }

    @Test("12-hour mode tints the cells") @MainActor
    func twelveHourTints() throws {
        // 02:00 and 05:00 in the morning read the same in both formats, so only the tint can differ.
        #expect(try pixelData(of: strip(secondary: "Pacific/Honolulu", hour12: false), scale: 4)
                != pixelData(of: strip(secondary: "Pacific/Honolulu", hour12: true), scale: 4))
    }

    @Test("The indicator runs down the right side when the second zone is ahead and down the left when it is behind",
          arguments: GlyphVariant.allCases) @MainActor
    func indicatorSide(variant: GlyphVariant) throws {
        /// Ink in the ring's own band along the second cell's left and right edges. Digits sit further in.
        func ink(secondary: String, primary: String) throws -> (left: Int, right: Int) {
            let reading = GlyphReading(
                secondary: .init(label: "AAA", timezone: timezone(secondary)),
                primary: .init(label: "BBB", timezone: timezone(primary)),
                hour12: false, hovered: false, at: reference
            )
            let scan = try RasterScan(of: TimeGlyph(reading: reading, variant: variant)
                .background(Color(hex: 0x2D2D2D)).environment(\.colorScheme, .dark), compositedOn: 0x2D)
            func pixels(_ points: CGFloat) -> Int { Int(points * RasterScan.pixelScale) }
            let band = pixels(DesignTokens.indicatorInset + DesignTokens.arcLineWidth)
            let left = pixels(DesignTokens.glyphHorizontalPadding), right = left + pixels(DesignTokens.cellSize.width)
            func count(_ columns: Range<Int>) -> Int {
                columns.reduce(0) { sum, x in sum + (0..<scan.height).count { scan.isInk(x, $0) } }
            }
            return (count(left..<left + band), count(right - band..<right))
        }
        let ahead = try ink(secondary: "Asia/Kolkata", primary: "America/Los_Angeles")
        #expect(ahead.right > 0 && ahead.left == 0, "\(ahead)")
        let behind = try ink(secondary: "America/Los_Angeles", primary: "Asia/Kolkata")
        #expect(behind.left > 0 && behind.right == 0, "\(behind)")
    }

    @Test("The second zone's minute is drawn in its own ink") @MainActor
    func swappedMinuteInk() throws {
        func minute(swapped: Bool) throws -> Data {
            try pixelData(of: TrailingMinute(minute: "45", blink: false, swapped: swapped, rollsUp: true, secondaryPeriod: nil), scale: 4)
        }
        #expect(try minute(swapped: false) != minute(swapped: true))
    }

    @Test("Arc and Segmented draw different indicators, and neither draws one for zones a whole number of hours apart") @MainActor
    func indicatorStyles() throws {
        #expect(try pixelData(of: strip(variant: .arc), scale: 4) != pixelData(of: strip(variant: .segmented), scale: 4))
        #expect(try pixelData(of: strip(secondary: "Asia/Tokyo", variant: .arc), scale: 4)
                == pixelData(of: strip(secondary: "Asia/Tokyo", variant: .segmented), scale: 4))
    }

    @Test("Hovering changes the minute without changing the clock's width") @MainActor
    func hoverKeepsTheWidth() throws {
        func image(hovered: Bool) throws -> NSImage {
            try #require(StatusItemRaster(scale: 1) {
                TimeGlyph(reading: exemplar(secondary: "Asia/Kathmandu", hovered: hovered))
            }.rasterize(pixelScale: 4))
        }
        let (idle, hovered) = (try image(hovered: false), try image(hovered: true))
        #expect(try pixelData(of: idle) != pixelData(of: hovered))
        #expect(idle.size == hovered.size)
    }

    @Test("The clock is equally wide whatever it shows, so its place in the menu bar never moves") @MainActor
    func fixedWidth() {
        let readings = ["Asia/Kathmandu", "Asia/Tokyo"].flatMap { zone in
            ["I", "WWWWW"].flatMap { label in
                [false, true].flatMap { hour12 in
                    [false, true].flatMap { hovered in
                        (0..<60).map { minute in
                            GlyphReading(
                                secondary: .init(label: label, timezone: timezone(zone)),
                                primary: .init(label: label, timezone: timezone("America/Los_Angeles")),
                                hour12: hour12, hovered: hovered,
                                at: reference.addingTimeInterval(TimeInterval(minute * 3660))
                            )
                        }
                    }
                }
            }
        }
        let widths = Set(readings.flatMap { reading in
            GlyphVariant.allCases.flatMap { variant in
                [false, true].map { blinkColon in
                    NSHostingView(rootView: TimeGlyph(reading: reading, variant: variant, blinkColon: blinkColon)).fittingSize.width
                }
            }
        })
        #expect(widths.count == 1, "\(widths)")
    }

    @Test("The Settings examples draw exactly the strip the menu bar shows") @MainActor
    func rasterMatchesTheStrip() throws {
        let pixelScale: CGFloat = 2 * 1.6  // retina display × chip magnification
        let glyph = TimeGlyph(reading: exemplar(secondary: "Asia/Kathmandu"))
        let produced = try #require(StatusItemRaster(scale: 1.6) { glyph }.rasterize(pixelScale: pixelScale))
        #expect(produced.size.height == DesignTokens.statusItemHeight)
        #expect(try pixelData(of: produced) == pixelData(of: glyph.statusItemStrip(), scale: pixelScale))
    }

    @Test("Each Settings card draws its own indicator, in the chosen hour format") @MainActor
    func optionCards() throws {
        func card(_ variant: GlyphVariant, hour12: Bool) throws -> Data {
            try pixelData(of: OptionCard(title: "Card", caption: "caption", selected: true, variant: variant,
                                         hour12: hour12, onSelect: {}).frame(width: DesignTokens.settingsControlWidth))
        }
        let arc = try card(.arc, hour12: false)
        #expect(try arc != card(.segmented, hour12: false))
        #expect(try arc != card(.arc, hour12: true))
    }

    @Test("No ink touches the strip's top or bottom edge, where macOS would clip it", arguments: [false, true]) @MainActor
    func fitsTheStrip(hovered: Bool) throws {
        let scan = try RasterScan(of: strip(hovered: hovered))
        func rowHasInk(_ y: Int) -> Bool { (0..<scan.width).contains { scan.isInk($0, y) } }
        let rows = (0..<scan.height).filter(rowHasInk)
        #expect(try #require(rows.first) > 0)
        #expect(try #require(rows.last) < scan.height - 1)
    }

    /// The documented core invariant, verified on real pixels: the zone label's
    /// ink must float clear of the cell top (labelCellGap's whole purpose — the
    /// label must read as detached from the hour block) and therefore never
    /// merge with the indicator ring's ink (a full-sweep arc is the worst case —
    /// the whole top edge is stroked). Scans every column of a rendered
    /// secondary cell.
    @Test("The zone label floats clear of its cell") @MainActor
    func labelInkFloatsClearOfCellAndIndicator() throws {
        let padding: CGFloat = 8
        let scan = try RasterScan(
            of: HourCell(label: "PDT", hour: "09", fraction: 1, variant: .arc, tone: .secondary)
                .padding(padding)
                .background(Color(hex: 0x2D2D2D))
                .environment(\.colorScheme, .dark),
            compositedOn: 0x2D
        )

        let cellTop = Int(padding * RasterScan.pixelScale)
        // The label's ink seats ~0.25pt below its line-box bottom (which sits
        // labelCellGap above the cell top), and antialiasing can eat another
        // ~0.25pt — the remainder of the gap must survive as visible clearance.
        let requiredClearance = Int((DesignTokens.labelCellGap - 0.5) * RasterScan.pixelScale)
        #expect(requiredClearance > 0, "labelCellGap too small to ever read as detached")
        // Scan past the ring band's inner edge; deeper is digit territory.
        let scanBottom = cellTop
            + Int((DesignTokens.indicatorInset + DesignTokens.arcLineWidth) * RasterScan.pixelScale)
        var labelInkBottom = -1  // deepest ink belonging to a run that began above the cell
        for x in 0..<scan.width {
            var previousWasInk = false
            var inkStart = 0
            for y in 0..<min(scanBottom, scan.height) {
                let ink = scan.isInk(x, y)
                if ink && !previousWasInk { inkStart = y }
                if ink, inkStart < cellTop {
                    labelInkBottom = max(labelInkBottom, y)
                }
                previousWasInk = ink
            }
        }
        #expect(labelInkBottom >= 0, "no label ink found above the cell")
        #expect(labelInkBottom < cellTop - requiredClearance,
                "label ink crowds the cell top — reads as attached to the block")
    }

    // MARK: TrailingMinute blink

    /// TrailingMinute's blink colon is a `TimelineView(.periodic(from: .now,
    /// by: 1))` with no injectable date — the ONLY way to exercise
    /// `ClockModel.colonVisible(at:)` on this actual rendering path (rather
    /// than as the pure function in ClockProperties) is to
    /// render at a real wall-clock instant and pin the result to that
    /// instant's second parity. Ink-pixel COUNT (not a hardcoded column) is
    /// the comparison, so it survives font/tracking changes.
    @Test("The blinking colon is drawn on even seconds and hidden on odd ones") @MainActor
    func blinkingColonHasMoreInkOnAnEvenSecondThanAnOdd() throws {
        /// Enters the wanted parity at the START of a second: spin until the
        /// parity is WRONG (the second under way has just run out), then spin
        /// until it flips back. Waiting only for the right parity would return
        /// with however little of that second remained — possibly ~0ms — and
        /// the render could land on the far side of the flip.
        func waitForEpochSecondParity(even: Bool) {
            func hasWantedParity() -> Bool {
                Int(Date().timeIntervalSince1970.rounded(.down)) % 2 == (even ? 0 : 1)
            }
            while hasWantedParity() { usleep(15_000) }
            while !hasWantedParity() { usleep(15_000) }
        }
        func inkPixelCount() throws -> Int {
            let scan = try RasterScan(
                of: TrailingMinute(minute: "00", blink: true, swapped: false, rollsUp: true, secondaryPeriod: nil)
                    .padding(4)
                    .background(Color(hex: 0x2D2D_2D))
                    .environment(\.colorScheme, .dark),
                compositedOn: 0x2D
            )
            var count = 0
            for y in 0..<scan.height {
                for x in 0..<scan.width where scan.isInk(x, y) {
                    count += 1
                }
            }
            return count
        }

        waitForEpochSecondParity(even: true)
        let evenCount = try inkPixelCount()
        waitForEpochSecondParity(even: false)
        let oddCount = try inkPixelCount()

        #expect(evenCount > oddCount, "colon ink should disappear on an odd second (blink hides it at opacity 0)")
    }
}
