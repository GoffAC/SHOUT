//
//  MenuBarView.swift
//  SHOUT
//

internal import SwiftUI

struct MenuBarView: View {
    @Environment(AppState.self) private var state
    @Environment(PermissionsManager.self) private var permissions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            statusRow

            Divider()

            if !permissions.allPermissionsGranted {
                Button(action: { openPreferences() }) {
                    Label("Setup Required", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                Divider()
            }

            Button("Open Preferences") {
                openPreferences()
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button("Quit SHOUT") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(4)
    }

    private var statusRow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(statusText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private var statusColor: Color {
        switch state.mode {
        case .idle: return .green
        case .recordingQuick, .recordingTransform: return .red
        case .processingQuick, .processingTransform: return .orange
        case .transformWindowOpen: return .blue
        }
    }

    private var statusText: String {
        switch state.mode {
        case .idle: return "Ready"
        case .recordingQuick: return "Recording (Quick)..."
        case .processingQuick: return "Transcribing..."
        case .recordingTransform: return "Recording (Transform)..."
        case .processingTransform: return "Transcribing..."
        case .transformWindowOpen: return "Transform window open"
        }
    }

    private func openPreferences() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate()
    }
}
