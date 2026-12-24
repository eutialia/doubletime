//
//  CellPerimeterProperties.swift
//  doubletimeTests
//

import CoreGraphics
import SwiftUI
import Testing
@testable import doubletime

/// The clock-face path the sub-hour indicator is drawn on.
struct CellPerimeterProperties {
    /// The arc is parameterized by path length from 12 o'clock, clockwise:
    /// trim 0.25/0.5/0.75 must land exactly on the right/bottom/left edge
    /// centers (each edge-center→edge-center quadrant is (w+h)/2 long
    /// regardless of aspect ratio).
    @Test(arguments: [
        (0.25, CGPoint(x: 19, y: 8)),
        (0.5, CGPoint(x: 9.5, y: 16)),
        (0.75, CGPoint(x: 0, y: 8)),
    ])
    @MainActor func perimeterQuarterLandsOnEdgeCenter(fraction: Double, expected: CGPoint) throws {
        let rect = CGRect(origin: .zero, size: DesignTokens.cellSize)
        let path = CellPerimeter().path(in: rect)
        let end = try #require(path.trimmedPath(from: 0, to: fraction).currentPoint)
        #expect(abs(end.x - expected.x) < 0.05)
        #expect(abs(end.y - expected.y) < 0.05)
    }

    @Test @MainActor func perimeterStartsAtTopCenter() throws {
        let rect = CGRect(origin: .zero, size: DesignTokens.cellSize)
        let start = try #require(CellPerimeter().path(in: rect)
            .trimmedPath(from: 0, to: 0.001).currentPoint)
        #expect(abs(start.x - 9.5) < 0.15)
        #expect(abs(start.y - 0) < 0.15)
    }

    /// Cross-checks `CellPerimeter.perimeterLength` against the path SwiftUI
    /// actually draws, not against a copy of its own formula (which could
    /// never fail): sample `trimmedPath(from:to:)` at ~200 evenly spaced `t`
    /// and sum the resulting chord lengths. Trim is proportional to arc
    /// length, so this reconstructs the true perimeter length. The formula
    /// sizes segmented-tick dash patterns, so it must track the drawn path
    /// exactly.
    @Test @MainActor func perimeterLengthMatchesFormula() throws {
        let rect = CGRect(origin: .zero, size: DesignTokens.cellSize)
        let path = CellPerimeter().path(in: rect)

        let sampleCount = 200
        var measuredLength: CGFloat = 0
        var previousPoint: CGPoint?
        for i in 0...sampleCount {
            let t = max(Double(i) / Double(sampleCount), 0.0001)
            let point = try #require(path.trimmedPath(from: 0, to: t).currentPoint)
            if let previousPoint {
                let dx = point.x - previousPoint.x
                let dy = point.y - previousPoint.y
                measuredLength += (dx * dx + dy * dy).squareRoot()
            }
            previousPoint = point
        }

        let formulaLength = CellPerimeter.perimeterLength(in: rect)
        #expect(abs(formulaLength - measuredLength) < 0.1)
    }
}
