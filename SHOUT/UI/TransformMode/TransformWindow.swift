//
//  TransformWindow.swift
//  SHOUT
//
//  Standard NSWindow controller for the Transform Mode editing window.
//  Resets AppState.mode to .idle when the user closes the window.
//

import AppKit
internal import SwiftUI

@MainActor
final class TransformWindowController: NSObject, NSWindowDelegate {

    private var window: NSWindow?

    func show() {
        if let existing = window, existing.isVisible {
            existing.orderFrontRegardless()
            existing.makeKeyAndOrderFront(nil)
            NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
            return
        }

        let content = TransformView()
            .environment(AppState.shared)

        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 580),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        w.title = "SHOUT — Transform"
        w.contentView = NSHostingView(rootView: content)
        w.center()
        w.isReleasedWhenClosed = false
        w.delegate = self
        window = w

        // LSUIElement apps are normally background-only. Switch to .regular so
        // this window can become key, then force it to the front.
        NSApp.setActivationPolicy(.regular)
        w.orderFrontRegardless()
        w.makeKeyAndOrderFront(nil)
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
    }

    func close() {
        window?.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        // Return to background-only mode when the window closes
        NSApp.setActivationPolicy(.accessory)
        Task { @MainActor in
            AppState.shared.mode = .idle
        }
    }
}
