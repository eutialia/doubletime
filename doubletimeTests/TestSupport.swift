//
//  TestSupport.swift
//  doubletimeTests
//

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import doubletime

/// Builds a UTC instant from calendar components (gregorian, pinned to the
/// UTC time zone) so every reference date in the suite is constructed the
/// same deterministic way regardless of the host's locale or time zone.
func utcInstant(year: Int = 2026, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

func timezone(_ identifier: String) -> TimeZone {
    TimeZone(identifier: identifier)!
}

/// 2026-04-20 12:00:00 UTC — a DST-stable reference instant (PDT in effect
/// for Los Angeles).
let reference = utcInstant(month: 4, day: 20, hour: 12)

/// User defaults that live and die with the instance. Every typed getter and setter routes through
/// these three overrides, so no test reaches the real preferences.
final class InMemoryDefaults: UserDefaults, @unchecked Sendable {
    private var values: [String: Any]

    init(_ values: [String: Any] = [:]) {
        self.values = values
        super.init(suiteName: nil)!
    }

    override func object(forKey defaultName: String) -> Any? { values[defaultName] }
    override func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
    override func removeObject(forKey defaultName: String) { values[defaultName] = nil }
}

/// SplitMix64: the same inputs for a property on every run.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}

/// Every zone the picker offers.
let allZones: [TimeZone] = TimezoneOption.all.map(\.timezone)

/// Instants a zone is likeliest to get wrong: around its clock changes and around midnight and noon
/// there, with random ones between, from 2024 to 2033.
func instants(for zone: TimeZone, using random: inout SeededGenerator) -> [Date] {
    let anywhere = Date(timeIntervalSince1970: .random(in: 1_704_067_200...1_988_150_400, using: &random))
    let transition = zone.nextDaylightSavingTimeTransition(after: anywhere)
    let localMidnight = anywhere.addingTimeInterval(
        -TimeInterval((Int(anywhere.timeIntervalSince1970) + zone.secondsFromGMT(for: anywhere)) % 86_400)
    )
    let edges = [localMidnight, localMidnight.addingTimeInterval(43_200), transition].compactMap(\.self)
    return [anywhere] + edges.flatMap { [$0.addingTimeInterval(-1), $0, $0.addingTimeInterval(1)] }
}

/// The zone's wall clock as plain arithmetic: whole seconds since 1970 at its own offset.
func wallSeconds(_ zone: TimeZone, _ date: Date) -> Int {
    Int(date.timeIntervalSince1970.rounded(.down)) + zone.secondsFromGMT(for: date)
}

/// A clock at `reference` with Los Angeles as the primary zone.
func exemplar(secondary: String, hour12: Bool = false, hovered: Bool = false) -> GlyphReading {
    GlyphReading(
        secondary: .init(label: "KAT", timezone: timezone(secondary)),
        primary: .init(label: "PDT", timezone: timezone("America/Los_Angeles")),
        hour12: hour12, hovered: hovered, at: reference
    )
}

/// The byte-level pixel snapshot every render test compares. One helper so the
/// `ImageRenderer` → `nsImage` → `tiffRepresentation` chain — and its two
/// failure points — is expressed once, with `#require` rather than a bare `!`.
/// `scale` matches `ImageRenderer`'s own default of 1 unless a caller needs a
/// denser render.
@MainActor func pixelData(of view: some View, scale: CGFloat = 1) throws -> Data {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    return try pixelData(of: renderer.nsImage)
}

/// The same snapshot for a view already rasterized through a production path
/// (`StatusItemRaster.rasterize`), which hands back an `NSImage?` directly.
@MainActor func pixelData(of image: NSImage?) throws -> Data {
    let image = try #require(image)
    return try #require(image.tiffRepresentation)
}

/// Rasterizes a view once and answers "is this pixel dense ink?" for the
/// pixel-scanning tests. The ink threshold is DERIVED from DesignTokens —
/// midway between the brightest chip-fill alpha and the dimmest ink alpha
/// (secondary label / dim ring mark) — so re-tuned opacities can't silently
/// blind the scans.
@MainActor struct RasterScan {
    /// Rendering density shared by all scans (16 subpixels per point).
    static let pixelScale: CGFloat = 16

    let width: Int
    let height: Int
    private let data: Data
    private let bytesPerRow: Int
    private let bytesPerPixel: Int
    /// Opaque backdrop the view was composited onto; nil ⇒ transparent
    /// background, ink is judged by the alpha channel instead of luminance.
    private let background: Int?

    init(of view: some View, compositedOn background: Int? = nil) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = Self.pixelScale
        let image = try #require(renderer.cgImage)
        width = image.width
        height = image.height
        data = try #require(image.dataProvider?.data as Data?)
        bytesPerRow = image.bytesPerRow
        bytesPerPixel = image.bitsPerPixel / 8
        self.background = background
    }

    /// Alpha midway between the faint cell fill and the dimmest dense ink.
    private var inkAlphaThreshold: Double {
        let fill = DesignTokens.chipFillAlpha(isPrimary: false, colorScheme: .dark)
        let ink = min(DesignTokens.secondaryLabelOpacity,
                      DesignTokens.markOpacity(isDim: true, colorScheme: .dark))
        return (fill + ink) / 2
    }

    /// True when the pixel carries dense ink (zone label, digits, or the
    /// indicator ring) rather than background or the faint cell fill.
    func isInk(_ x: Int, _ y: Int) -> Bool {
        let offset = y * bytesPerRow + x * bytesPerPixel
        if let background {
            // White ink at alpha a over gray b has luminance b + a(255 − b).
            let luminance = (Int(data[offset]) + Int(data[offset + 1]) + Int(data[offset + 2])) / 3
            return Double(luminance) > Double(background) + inkAlphaThreshold * Double(255 - background)
        }
        return Double(data[offset + 3]) > inkAlphaThreshold * 255
    }
}
