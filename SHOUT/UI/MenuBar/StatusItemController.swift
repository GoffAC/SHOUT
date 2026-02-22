//
//  StatusItemController.swift
//  SHOUT
//

import AppKit

/// Manages the NSStatusItem icon and animates it based on AppState.mode.
@MainActor
final class StatusItemController {
    private let statusItem: NSStatusItem
    private var animationTimer: Timer?
    private var pollTimer: Timer?
    private var iconToggle = false
    private var lastMode: AppState.Mode = .idle

    init(statusItem: NSStatusItem) {
        self.statusItem = statusItem
        setIcon("mic.circle")
        startPolling()
    }

    private func startPolling() {
        // Poll AppState.mode every 0.2s to react to state changes.
        // Using a timer rather than Combine since AppState uses @Observable (not ObservableObject).
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let current = AppState.shared.mode
                if current != self.lastMode {
                    self.lastMode = current
                    self.update(for: current)
                }
            }
        }
    }

    private func update(for mode: AppState.Mode) {
        animationTimer?.invalidate()
        animationTimer = nil
        iconToggle = false

        switch mode {
        case .idle:
            setIcon("mic.circle")

        case .recordingQuick, .recordingTransform:
            setIcon("waveform.circle.fill")
            animationTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
                guard let self else { return }
                Task { @MainActor in
                    self.iconToggle.toggle()
                    self.setIcon(self.iconToggle ? "waveform.circle" : "waveform.circle.fill")
                }
            }

        case .processingQuick, .processingTransform:
            setIcon("arrow.clockwise.circle")

        case .transformWindowOpen:
            setIcon("text.bubble.fill")
        }
    }

    private func setIcon(_ name: String) {
        guard let button = statusItem.button else { return }
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "SHOUT")
        image?.isTemplate = true
        button.image = image
    }
}
