//
//  OutputPanel.swift
//  SHOUT
//
//  Right panel: editable Claude output + "Copied!" badge overlay.
//

internal import SwiftUI

struct OutputPanel: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state

        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Output")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    if let error = state.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 4)

                TextEditor(text: $state.transformOutput)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
            }

            // "Copied!" badge
            if state.isClipboardCopied {
                ClipboardBadgeView()
                    .padding(10)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(duration: 0.25), value: state.isClipboardCopied)
    }
}
