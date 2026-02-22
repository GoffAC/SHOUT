//
//  PermissionsManager.swift
//  SHOUT
//

import Foundation
import AVFoundation
import AppKit
import ApplicationServices
import Observation

@MainActor
@Observable
final class PermissionsManager {
    var hasMicrophoneAccess: Bool = false
    var hasAccessibilityAccess: Bool = false

    private var accessibilityPollTimer: Timer?

    init() {
        checkMicrophone()
        checkAccessibility()
    }

    func checkAll() {
        checkMicrophone()
        checkAccessibility()
    }

    // MARK: - Microphone

    func checkMicrophone() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            hasMicrophoneAccess = true
        case .notDetermined:
            Task { await requestMicrophone() }
        default:
            hasMicrophoneAccess = false
        }
    }

    func requestMicrophone() async {
        hasMicrophoneAccess = await AVCaptureDevice.requestAccess(for: .audio)
    }

    // MARK: - Accessibility

    func checkAccessibility() {
        hasAccessibilityAccess = AXIsProcessTrusted()
        // Always poll — picks up the case where the user granted access before or after launch
        startAccessibilityPolling()
    }

    func requestAccessibility() {
        // AXIsProcessTrustedWithOptions with prompt=true registers the running binary
        // with TCC and shows the system accessibility dialog (or opens System Settings).
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
        startAccessibilityPolling()
    }

    func startAccessibilityPolling() {
        guard accessibilityPollTimer == nil else { return }
        accessibilityPollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if AXIsProcessTrusted() {
                    self.hasAccessibilityAccess = true
                    self.stopAccessibilityPolling()
                    NotificationCenter.default.post(name: .accessibilityGranted, object: nil)
                }
            }
        }
    }

    func stopAccessibilityPolling() {
        accessibilityPollTimer?.invalidate()
        accessibilityPollTimer = nil
    }

    var allPermissionsGranted: Bool {
        hasMicrophoneAccess && hasAccessibilityAccess
    }
}

extension Notification.Name {
    static let accessibilityGranted = Notification.Name("SHOUTAccessibilityGranted")
}
