//
//  ZoneRowControl.swift
//  doubletime
//

import SwiftUI

/// The control cluster for a city row: a dropdown-styled button that opens the
/// zone-picker popover, a monospaced code field (the override, or the derived
/// default), and the faint word "label". All edits commit to ClockModel
/// immediately (the real menu bar is the live preview).
struct ZoneRowControl: View {
    @Bindable var clock: ClockModel
    let isPrimary: Bool

    @State private var showPicker = false

    var body: some View {
        HStack(spacing: 8) {
            dropdownButton
            codeField
            Text("label")
                .font(DesignTokens.settingsCaption)
                .foregroundStyle(DesignTokens.textFaint)
        }
    }

    private var dropdownButton: some View {
        Button {
            showPicker = true
        } label: {
            HStack(spacing: 6) {
                Text(clock.zoneTitle(isPrimary: isPrimary, at: .now))
                    .font(DesignTokens.settingsBody.weight(.medium))
                    .foregroundStyle(DesignTokens.textStrong)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DesignTokens.textMuted)
            }
            .padding(.horizontal, 10)
            .frame(width: 210, height: 26)
            .background(fieldChrome)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showPicker, arrowEdge: .bottom) {
            TimezoneSearchList(
                referenceTimezone: isPrimary ? clock.secondaryTimezone : clock.primaryTimezone,
                includeSystemRow: isPrimary,
                currentIdentifier: isPrimary ? clock.primaryTimezoneIdentifier : clock.secondaryTimezone.identifier
            ) { identifier in
                // Changing the city clears the label override (the field then
                // shows the new zone's derived code) — see ClockModel.
                clock.commitZone(identifier: identifier, isPrimary: isPrimary)
                showPicker = false
            }
        }
    }

    private var codeField: some View {
        TextField("", text: codeBinding)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(DesignTokens.settingsMono.weight(.medium))
            .foregroundStyle(DesignTokens.textStrong)
            .frame(width: 58, height: 26)
            .background(fieldChrome)
            .accessibilityLabel(isPrimary ? "Primary zone code" : "Secondary zone code")
    }

    private var fieldChrome: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(DesignTokens.fieldBackground)
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(DesignTokens.fieldBorder, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.06), radius: 1, y: 1)
    }

    // A settings surface, not the live glyph — `.now` is fine for the derived code.
    private var codeBinding: Binding<String> {
        Binding(
            get: { clock.label(isPrimary: isPrimary, at: .now) },
            set: { clock.typeLabel($0, isPrimary: isPrimary, at: .now) }
        )
    }
}
