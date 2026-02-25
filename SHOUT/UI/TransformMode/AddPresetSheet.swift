//
//  AddPresetSheet.swift
//  SHOUT
//
//  Sheet for creating a new preset.
//

internal import SwiftUI

struct AddPresetSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    let initialPreset: Preset?
    let onSave: (Preset) -> Void
    let onDelete: (() -> Void)?

    @State private var name: String
    @State private var systemPrompt: String
    
    init(initialPreset: Preset? = nil, onSave: @escaping (Preset) -> Void, onDelete: (() -> Void)? = nil) {
        self.initialPreset = initialPreset
        self.onSave = onSave
        self.onDelete = onDelete
        _name = State(initialValue: initialPreset?.name ?? "")
        _systemPrompt = State(initialValue: initialPreset?.systemPrompt ?? "")
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !systemPrompt.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(initialPreset == nil ? "New Preset" : "Edit Preset")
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
                if initialPreset != nil {
                    Button(role: .destructive) {
                        onDelete?()
                        dismiss()
                    } label: {
                        Text("Delete")
                    }
                }
                
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Button("Save") {
                    var preset = initialPreset ?? Preset(
                        name: "",
                        systemPrompt: "",
                        sortOrder: 0
                    )
                    
                    preset.name = name.trimmingCharacters(in: .whitespaces)
                    preset.systemPrompt = systemPrompt.trimmingCharacters(in: .whitespaces)
                    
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
