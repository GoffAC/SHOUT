//
//  PasteSimulator.swift
//  SHOUT
//
//  Re-activates the previously frontmost application and simulates Cmd+V
//  to paste the transcribed text without stealing focus permanently.
//

import AppKit
import CoreGraphics
import OSLog

private let psLogger = Logger(subsystem: "goffac.SHOUT", category: "PasteSimulator")

enum PasteSimulator {

    /// Re-activate `app` and post a synthetic Cmd+V after a brief delay.
    /// The delay lets the app finish activating before the keystroke arrives.
    static func paste(into app: NSRunningApplication) {
        psLogger.info("Pasting into \(app.localizedName ?? "unknown")")

        app.activate()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            postCmdV()
        }
    }

    private static func postCmdV() {
        guard let src = CGEventSource(stateID: .hidSystemState) else {
            psLogger.error("Could not create CGEventSource for Cmd+V")
            return
        }

        // Keycode 9 = 'v'
        guard
            let keyDown = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: true),
            let keyUp   = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: false)
        else {
            psLogger.error("Could not create CGEvent for Cmd+V")
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags   = .maskCommand

        keyDown.post(tap: .cgAnnotatedSessionEventTap)
        keyUp.post(tap: .cgAnnotatedSessionEventTap)

        psLogger.info("Cmd+V posted")
    }
}
