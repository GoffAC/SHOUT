//
//  AddPresetSheet.swift
//  SHOUT
//
//  Sheet for creating a new preset.
//

internal import SwiftUI

struct AddPresetSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Preset) -> Void

    @State private var name: String = ""
    @State private var systemPrompt: String = ""

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !systemPrompt.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Preset")
                .font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                Text("Name").font(.caption).foregroundStyle(.secondary)
                TextField("e.g. Slack Message", text: $name)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("System Prompt").font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $systemPrompt)
                    .font(.body)
                    .frame(minHeight: 120)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.secondary.opacity(0.3), lineWidth: 1)
                    )
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Button("Save") {
                    let preset = Preset(
                        name: name.trimmingCharacters(in: .whitespaces),
                        systemPrompt: systemPrompt.trimmingCharacters(in: .whitespaces),
                        sortOrder: 0   // PresetStore assigns final sort order
                    )
                    onSave(preset)
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!isValid)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}
