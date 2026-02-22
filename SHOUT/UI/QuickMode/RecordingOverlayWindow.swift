//
//  RecordingOverlayWindow.swift
//  SHOUT
//
//  Non-activating floating NSPanel anchored to the bottom-center of the
//  main screen. Never steals keyboard focus from the target application.
//

import AppKit
internal import SwiftUI

@MainActor
final class RecordingOverlayWindowController {

    private var panel: NSPanel?

    // MARK: - Show / Hide

    func show() {
        if panel == nil {
            panel = makePanel()
        }
        positionPanel()
        panel?.orderFrontRegardless()   // Never makeKeyAndOrderFront — must not steal focus
    }

    func hide() {
        panel?.orderOut(nil)
    }

    // MARK: - Panel construction

    private func makePanel() -> NSPanel {
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 56),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isFloatingPanel = true
        p.level = .floating
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false          // We draw our own shadow in SwiftUI
        p.collectionBehavior = [.canJoinAllSpaces, .stationary]
        p.isMovableByWindowBackground = false

        let content = RecordingOverlayView()
            .environment(AppState.shared)
        p.contentView = NSHostingView(rootView: content)
        return p
    }

    // MARK: - Positioning

    private func positionPanel() {
        guard let panel, let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size

        // Bottom-center, 40pt above the Dock / bottom edge
        let x = screenFrame.midX - panelSize.width / 2
        let y = screenFrame.minY + 40
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
