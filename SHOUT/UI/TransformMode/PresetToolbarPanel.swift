//
//  PresetToolbarPanel.swift
//  SHOUT
//
//  Center column: scrollable list of preset buttons + Add / Manage controls.
//

internal import SwiftUI

struct PresetToolbarPanel: View {
    let presets: [Preset]
    let processingPresetID: UUID?
    let onApply: (Preset) -> Void
    let onEdit: (Preset) -> Void
    let onDelete: (Preset) -> Void
    let onAdd: () -> Void
    let onMove: (IndexSet, Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("Presets")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.top, 12)
                .padding(.bottom, 6)

            List {
                ForEach(presets) { preset in
                    PresetButton(
                        preset: preset,
                        isProcessing: processingPresetID == preset.id,
                        onApply: { onApply(preset) },
                        onEdit: { onEdit(preset) },
                        onDelete: { onDelete(preset) }
                    )
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6))
                }
                .onMove { from, to in onMove(from, to) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)

            Divider()

            // Bottom toolbar
            HStack {
                Button(action: onAdd) {
                    Label("Add", systemImage: "plus")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .frame(maxHeight: .infinity)
    }
}

// MARK: - Individual preset button

private struct PresetButton: View {
    let preset: Preset
    let isProcessing: Bool
    let onApply: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack {
            if isProcessing {
                ProgressView()
                    .scaleEffect(0.65)
                    .frame(width: 14, height: 14)
            }
            Text(preset.name)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(Color.accentColor.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onEdit)
        .onTapGesture(count: 1, perform: onApply)
        .contextMenu {
            Button("Edit \"\(preset.name)\"") {
                onEdit()
            }
            
            Divider()
            
            Button(role: .destructive, action: onDelete) {
                Text("Delete \"\(preset.name)\"")
            }
        }
    }
}
