//
//  TranscriptionPanel.swift
//  SHOUT
//
//  Left panel of the Transform window — editable transcription text.
//

internal import SwiftUI

struct TranscriptionPanel: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state

        VStack(alignment: .leading, spacing: 0) {
            Text("Transcription")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 4)

            TextEditor(text: $state.transcribedText)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
