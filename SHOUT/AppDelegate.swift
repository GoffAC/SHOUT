//
//  AppDelegate.swift
//  SHOUT
//

import AppKit
import OSLog
internal import SwiftUI

private let logger = Logger(subsystem: "goffac.SHOUT", category: "AppDelegate")

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var statusItemController: StatusItemController!
    private var preferencesWindow: NSWindow?
    let hotkeyMonitor = HotkeyMonitor()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupHotkeyMonitor()
        AppState.shared.permissionsManager.checkAll()

        // If accessibility is already granted, start the monitor immediately
        let trusted = AXIsProcessTrusted()
        logger.info("AXIsProcessTrusted = \(trusted)")
        if trusted {
            hotkeyMonitor.start()
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(accessibilityGranted),
            name: .accessibilityGranted,
            object: nil
        )
        cleanupOrphanedAudioFiles()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyMonitor.stop()
    }

    // MARK: - Hotkey Monitor

    private func setupHotkeyMonitor() {
        hotkeyMonitor.onQuickModeTrigger = {
            logger.info("Quick Mode triggered")
            AppState.shared.activateQuickMode()
        }
        hotkeyMonitor.onQuickModeStop = {
            logger.info("Quick Mode stop (second double-tap)")
            Task { await AppState.shared.stopQuickRecording() }
        }
        hotkeyMonitor.onTransformModeTrigger = {
            logger.info("Transform Mode triggered")
            AppState.shared.activateTransformMode()
        }
        hotkeyMonitor.onTransformModeStop = {
            logger.info("Transform Mode stop (second double-tap)")
            Task { await AppState.shared.stopTransformRecording() }
        }
    }

    @objc private func accessibilityGranted() {
        logger.info("accessibilityGranted notification received, calling start()")
        hotkeyMonitor.start()
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItemController = StatusItemController(statusItem: statusItem)

        let menu = NSMenu()

        let statusMenuItem = NSMenuItem(title: "SHOUT — Ready", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)

        menu.addItem(.separator())

        let prefsItem = NSMenuItem(title: "Preferences…", action: #selector(openPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit SHOUT", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Preferences Window

    @objc func openPreferences() {
        if let window = preferencesWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }

        let contentView = PreferencesView()
            .environment(AppState.shared)
            .environment(AppState.shared.permissionsManager)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 400),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "SHOUT Preferences"
        window.contentView = NSHostingView(rootView: contentView)
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        preferencesWindow = window
    }

    // MARK: - Cleanup

    private func cleanupOrphanedAudioFiles() {
        let tmp = FileManager.default.temporaryDirectory
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: tmp, includingPropertiesForKeys: nil
        ) else { return }
        for file in files where file.pathExtension == "wav" || file.pathExtension == "m4a" {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
