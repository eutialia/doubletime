//
//  StatusBarView.swift
//  doubletime
//

import SwiftUI

struct StatusBarView: View {
    var clock: ClockModel
    /// Reports what the clock says aloud, for the owner to set on the status item's button: AppKit
    /// treats that button as a leaf, so nothing inside it reaches VoiceOver.
    var onSpokenChange: (String) -> Void = { _ in }

    // The status item's NSHostingView is the app's only always-alive SwiftUI
    // context, so the Settings scene is opened from here (AppDelegate posts
    // .openAppSettings from the AppKit menu item).
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        // Per-minute ticks refresh the digits; the colon runs its own per-second
        // timeline when blinking (see TrailingMinute), so the whole glyph never
        // rebuilds every second.
        TimelineView(.everyMinute) { context in
            glyph(at: context.date)
        }
        .fixedSize()
        .onReceive(NotificationCenter.default.publisher(for: .openAppSettings)) { _ in
            openSettings()
        }
    }

    private func glyph(at date: Date) -> some View {
        let reading = clock.glyph(at: date)
        return TimeGlyph(reading: reading, variant: clock.variant, blinkColon: clock.blinkColon)
            .onChange(of: reading.spoken, initial: true) { _, spoken in
                onSpokenChange(spoken)
            }
            // Shift the ensemble down so the label rides inside the fixed 22pt
            // status button (no top clip on unfocused displays). Settings exemplars
            // apply the SAME nudge via View.statusItemStrip — only the strip height
            // and appearance differ here, because the real menu bar supplies the
            // button height and its own light/dark appearance.
            .offset(y: DesignTokens.statusItemGlyphNudge)
    }
}
