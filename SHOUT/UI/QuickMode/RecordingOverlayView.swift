//
//  RecordingOverlayView.swift
//  SHOUT
//
//  Compact floating overlay shown during Quick Mode recording/processing.
//  Displays live waveform while recording, a spinner while processing,
//  and a brief error message on failure.
//

internal import SwiftUI

struct RecordingOverlayView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ZStack {
            // Background pill
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
                )

            content
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
        }
        .frame(width: 260, height: 56)
        .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
    }

    @ViewBuilder
    private var content: some View {
        switch state.mode {
        case .recordingQuick, .recordingTransform:
            HStack(spacing: 12) {
                Image(systemName: "waveform.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse)

                WaveformView(samples: state.waveformSamples)
                    .frame(height: 28)
                    .frame(maxWidth: .infinity)
            }

        case .processingQuick, .processingTransform:
            HStack(spacing: 10) {
                ProgressView()
                    .scaleEffect(0.8)
                Text("Transcribing…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }

        default:
            // Error or brief flash state
            if let error = state.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(error)
                        .font(.system(size: 12))
                        .lineLimit(2)
                        .foregroundStyle(.primary)
                    
                    if state.canRetry {
                        Spacer()
                        Button("Retry") {
                            state.retryTranscription()
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.8))
                        .clipShape(Capsule())
                        .font(.system(size: 11, weight: .semibold))
                    }
                }
            } else {
                EmptyView()
            }
        }
    }
}
