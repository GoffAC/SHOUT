//
//  TransformView.swift
//  SHOUT
//
//  Root view for the Transform Mode window: transcription panel | preset toolbar | output panel.
//

internal import SwiftUI

struct TransformView: View {
    @Environment(AppState.self) private var state
    @State private var presetStore = PresetStore()
    @State private var showAddPreset = false
    @State private var editingPreset: Preset? = nil
    @State private var isProcessing = false
    @State private var processingPresetID: UUID? = nil

    private let claudeService = ClaudeService()

    var body: some View {
        HStack(spacing: 0) {
            // Left: editable transcription
            TranscriptionPanel()

            Divider()

            // Center: preset buttons
            PresetToolbarPanel(
                presets: presetStore.presets,
                processingPresetID: processingPresetID,
                onApply: { preset in applyPreset(preset) },
                onEdit: { preset in
                    editingPreset = preset
                    showAddPreset = true
                },
                onDelete: { preset in presetStore.delete(preset) },
                onAdd: {
                    editingPreset = nil
                    showAddPreset = true
                },
                onMove: { from, to in presetStore.move(from: from, to: to) }
            )
            .frame(width: 148)

            Divider()

            // Right: output panel
            OutputPanel()
        }
        .frame(minWidth: 900, minHeight: 540)
        .sheet(isPresented: $showAddPreset) {
            AddPresetSheet(
                initialPreset: editingPreset,
                onSave: { preset in
                    if editingPreset != nil {
                        presetStore.update(preset)
                    } else {
                        presetStore.add(preset)
                    }
                    editingPreset = nil
                },
                onDelete: {
                    if let preset = editingPreset {
                        presetStore.delete(preset)
                    }
                    editingPreset = nil
                }
            )
        }
        .environment(presetStore)
    }

    // MARK: - Apply Preset

    private func applyPreset(_ preset: Preset) {
        guard !isProcessing else { return }
        isProcessing = true
        processingPresetID = preset.id

        let inputText = state.transcribedText

        Task {
            defer {
                isProcessing = false
                processingPresetID = nil
            }
            do {
                let output = try await claudeService.transform(
                    text: inputText,
                    systemPrompt: preset.systemPrompt
                )
                state.transformOutput = output
                // Auto-copy to clipboard
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(output, forType: .string)
                state.isClipboardCopied = true
                // Flash badge for 2 seconds
                try? await Task.sleep(for: .seconds(2))
                state.isClipboardCopied = false
            } catch {
                state.errorMessage = error.localizedDescription
                try? await Task.sleep(for: .seconds(3))
                state.errorMessage = nil
            }
        }
    }
}
