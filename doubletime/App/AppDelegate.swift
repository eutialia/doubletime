//
//  AppDelegate.swift
//  doubletime
//

import AppIntents
import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let statusItemPadding: CGFloat = 4

    let clock = ClockModel()
    let loginItem = LoginItemModel()
    private var statusItem: NSStatusItem?
    private var hostingView: NSHostingView<StatusBarView>!
    private var hoverTracker: StatusItemHoverTracker?
    private var statusMenu: StatusMenuController?
    /// The intents' `@Dependency var clock` resolves from this registration.
    /// It happens at init, the earliest point the instance exists, because
    /// AppIntents gives no ordering guarantee against the launch callbacks
    /// when Siri or Shortcuts is what launched the app.
    override init() {
        super.init()
        AppDependencyManager.shared.add { [clock = self.clock] in clock }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The status bar never derives an item's length from SwiftUI content
        // (variableLength + subview constraints collapses to zero width), so
        // the length is set here, once: the glyph is equally wide whatever it shows.
        hostingView = NSHostingView(rootView: StatusBarView(
            clock: clock,
            onSpokenChange: { [weak self] spoken in
                Task { @MainActor in
                    self?.statusItem?.button?.setAccessibilityLabel(spoken)
                }
            }
        ))
        hostingView.layoutSubtreeIfNeeded()

        let statusItem = NSStatusBar.system.statusItem(
            withLength: ceil(hostingView.fittingSize.width) + Self.statusItemPadding
        )
        self.statusItem = statusItem
        if let button = statusItem.button {
            hostingView.frame = button.bounds
            hostingView.autoresizingMask = [.width, .height]
            button.addSubview(hostingView)

            // Hover rolls the trailing :mm to the secondary minute (TimeGlyph).
            // Tracked on the button so the whole item, padding included, is the
            // hover surface.
            hoverTracker = StatusItemHoverTracker(view: button) { [clock] hovering in
                clock.pointerIsOverStatusItem = hovering
            }
        }

        // AppKit guarantees neither a mouseExited when the menu captures the
        // pointer nor a mouseEntered if the pointer is still over the item when
        // the menu closes — force-sync hover around the menu's lifetime.
        let statusMenu = StatusMenuController(
            clock: clock,
            onClose: { [weak self] in self?.hoverTracker?.sync() },
            onSettings: { [weak self] in self?.openSettings() },
            onQuit: { NSApplication.shared.terminate(nil) }
        )
        self.statusMenu = statusMenu
        statusItem.menu = statusMenu.menu
    }

    /// The user can flip the login item in System Settings while the app runs.
    func applicationDidBecomeActive(_ notification: Notification) {
        loginItem.refresh()
    }

    /// The onboarding `Window` scene makes SwiftUI treat this as a single-window
    /// app, which quits when that window closes and takes the clock with it.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: .openAppSettings, object: nil)
    }
}
