//
//  HotkeyMonitor.swift
//  SHOUT
//
//  Detects double-tap of Right Command (Quick Mode) and Right Option (Transform Mode)
//  using a passive CGEventTap. Events always pass through to the target application.
//

import CoreGraphics
import Carbon
import AppKit
import OSLog

private let hmLogger = Logger(subsystem: "goffac.SHOUT", category: "HotkeyMonitor")

// MARK: - Keycodes

private let kRightCommand: CGKeyCode = 54
private let kRightOption:  CGKeyCode = 61

// MARK: - HotkeyMonitor

final class HotkeyMonitor {
    var onQuickModeTrigger:     (() -> Void)?
    var onQuickModeStop:        (() -> Void)?
    var onTransformModeTrigger: (() -> Void)?
    var onTransformModeStop:    (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // Last tap timestamps, per key
    private var lastRightCmdTime: CFAbsoluteTime = 0
    private var lastRightOptTime: CFAbsoluteTime = 0

    // MARK: - Start / Stop

    func start() {
        hmLogger.info("start() called, AXIsProcessTrusted=\(AXIsProcessTrusted())")
        guard AXIsProcessTrusted() else {
            hmLogger.warning("Accessibility not granted — cannot start.")
            return
        }
        guard eventTap == nil else {
            hmLogger.info("Already running.")
            return
        }

        // Modifier keys (Command, Option) fire flagsChanged, not keyDown
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
                 | CGEventMask(1 << CGEventType.flagsChanged.rawValue)

        // Pass self as userInfo via an unretained pointer.
        // The tap is passive (.defaultTap) so events always pass through.
        let selfPtr = Unmanaged.passRetained(self)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: eventTapCallback,
            userInfo: selfPtr.toOpaque()
        ) else {
            selfPtr.release()
            hmLogger.error("Failed to create event tap — CGEvent.tapCreate returned nil.")
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        hmLogger.info("Started successfully.")
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
        }
        eventTap = nil
        runLoopSource = nil
        print("[HotkeyMonitor] Stopped.")
    }

    // Called from the C callback when the tap is disabled by timeout
    fileprivate func reEnable() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    // MARK: - Double-tap logic

    fileprivate func handleKeyDown(keyCode: CGKeyCode, flags: CGEventFlags) {
        let now = CFAbsoluteTimeGetCurrent()
        // Read window from settings — safe because this is called on main thread via DispatchQueue
        let windowSecs = AppSettings.shared.doubleTapWindowMs / 1000.0

        // Only fire when the key is the sole active modifier
        let relevantFlags = flags.intersection([.maskCommand, .maskAlternate, .maskShift, .maskControl])
        hmLogger.info("handleKeyDown keyCode=\(keyCode) relevantFlags=\(relevantFlags.rawValue) windowSecs=\(windowSecs)")

        switch keyCode {
        case kRightCommand:
            hmLogger.info("RightCmd: relevantFlags=\(relevantFlags.rawValue) maskCommand=\(CGEventFlags.maskCommand.rawValue) match=\(relevantFlags == .maskCommand)")
            guard relevantFlags == .maskCommand else {
                hmLogger.info("RightCmd: guard FAILED — extra modifier flags present, ignoring")
                return
            }
            let delta = now - lastRightCmdTime
            hmLogger.info("RightCmd: delta=\(delta) windowSecs=\(windowSecs) lastTime=\(self.lastRightCmdTime)")
            if delta < windowSecs && delta > 0 {
                hmLogger.info("RightCmd: DOUBLE-TAP DETECTED — firing Quick Mode")
                lastRightCmdTime = 0
                fireQuickMode()
            } else {
                hmLogger.info("RightCmd: first tap recorded")
                lastRightCmdTime = now
            }

        case kRightOption:
            guard relevantFlags == .maskAlternate else {
                hmLogger.info("RightOpt: guard FAILED — extra modifier flags present, ignoring")
                return
            }
            let delta = now - lastRightOptTime
            hmLogger.info("RightOpt: delta=\(delta) windowSecs=\(windowSecs) lastTime=\(self.lastRightOptTime)")
            if delta < windowSecs && delta > 0 {
                hmLogger.info("RightOpt: DOUBLE-TAP DETECTED — firing Transform Mode")
                lastRightOptTime = 0
                fireTransformMode()
            } else {
                hmLogger.info("RightOpt: first tap recorded")
                lastRightOptTime = now
            }

        default:
            break
        }
    }

    private func fireQuickMode() {
        // Capture frontmost app NOW, before any window appears
        let frontmost = NSWorkspace.shared.frontmostApplication
        DispatchQueue.main.async {
            let state = AppState.shared
            if state.mode == .recordingQuick {
                self.onQuickModeStop?()
            } else if state.mode == .idle {
                AppState.shared.pendingFrontmostApp = frontmost
                self.onQuickModeTrigger?()
            }
        }
    }

    private func fireTransformMode() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        DispatchQueue.main.async {
            let state = AppState.shared
            if state.mode == .recordingTransform {
                self.onTransformModeStop?()
            } else if state.mode == .idle {
                AppState.shared.pendingFrontmostApp = frontmost
                self.onTransformModeTrigger?()
            }
        }
    }
}

// MARK: - C Event Tap Callback (must be a free function)

private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let ptr = userInfo else { return Unmanaged.passRetained(event) }
    let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(ptr).takeUnretainedValue()

    // Re-enable tap if the kernel disabled it due to timeout (0xFFFFFFFE) or user input (0xFFFFFFFD)
    if type.rawValue == 0xFFFFFFFE || type.rawValue == 0xFFFFFFFD {
        monitor.reEnable()
        return nil
    }

    let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
    let flags   = event.flags

    // Modifier keys (Cmd, Option) fire flagsChanged, not keyDown.
    // We treat a flagsChanged event for our keys as a "press" when the
    // modifier bit is present (key going down), and ignore the release.
    if type == .flagsChanged {
        if keyCode == kRightCommand || keyCode == kRightOption {
            hmLogger.debug("flagsChanged keyCode=\(keyCode) flags=\(flags.rawValue)")
            // Only fire on the down stroke (modifier bit is set in flags)
            let isDown: Bool
            if keyCode == kRightCommand {
                isDown = flags.contains(.maskCommand)
            } else {
                isDown = flags.contains(.maskAlternate)
            }
            if isDown {
                DispatchQueue.main.async {
                    monitor.handleKeyDown(keyCode: keyCode, flags: flags)
                }
            }
        }
        return Unmanaged.passRetained(event)
    }

    guard type == .keyDown else { return Unmanaged.passRetained(event) }

    hmLogger.debug("keyDown keyCode=\(keyCode) flags=\(flags.rawValue)")

    // Always pass the event through — we are passive listeners only
    return Unmanaged.passRetained(event)
}
