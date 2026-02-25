//
//  AppState.swift
//  SHOUT
//

import Foundation
import AppKit
import Observation
import OSLog

private let stateLogger = Logger(subsystem: "goffac.SHOUT", category: "AppState")

@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    enum Mode: Equatable {
        case idle
        case recordingQuick
        case processingQuick
        case recordingTransform
        case processingTransform
        case transformWindowOpen
    }

    var mode: Mode = .idle
    var waveformSamples: [Float] = Array(repeating: 0, count: 60)
    var transcribedText: String = ""
    var transformOutput: String = ""
    var errorMessage: String? = nil
    var isClipboardCopied: Bool = false

    let settings = AppSettings.shared
    let permissionsManager = PermissionsManager()

    // Set by hotkey callback before any window is shown
    var pendingFrontmostApp: NSRunningApplication? = nil
    var pendingQuickAudioURL: URL? = nil
    var lastAudioURL: URL? = nil
    var canRetry: Bool = false
    private var dismissTask: Task<Void, Never>? = nil

    // MARK: - Services

    let recorder = AudioRecorder()
    let transcriptionService: TranscriptionService = WhisperTranscriptionService()

    // MARK: - Window Controllers (lazy — created on first use)

    private(set) var overlayWindowController = RecordingOverlayWindowController()
    private(set) var transformWindowController = TransformWindowController()

    // MARK: - Init

    private init() {
        recorder.onWaveformSample = { [weak self] sample in
            guard let self else { return }
            self.waveformSamples.append(sample)
            if self.waveformSamples.count > 60 {
                self.waveformSamples.removeFirst()
            }
        }
    }

    // MARK: - Quick Mode

    func activateQuickMode() {
        guard mode == .idle else { return }
        stateLogger.info("activateQuickMode")
        waveformSamples = Array(repeating: 0, count: 60)
        errorMessage = nil
        canRetry = false
        lastAudioURL = nil
        dismissTask?.cancel()
        dismissTask = nil
        mode = .recordingQuick
        overlayWindowController.show()

        do {
            try recorder.startRecording()
        } catch {
            stateLogger.error("Failed to start recording: \(error)")
            errorMessage = error.localizedDescription
            mode = .idle
            scheduleOverlayDismiss()
            return
        }

        // Auto-stop on silence
        recorder.onSilenceDetected = { [weak self] in
            guard self?.mode == .recordingQuick else { return }
            Task { await self?.stopQuickRecording() }
        }
    }

    func stopQuickRecording() async {
        guard mode == .recordingQuick || mode == .processingQuick else { return }
        stateLogger.info("stopQuickRecording")

        let audioURL = recorder.stopRecording()
        mode = .processingQuick

        guard let url = audioURL else {
            stateLogger.error("No audio URL from recorder")
            finishQuickMode(error: "Recording failed.", delay: 2.0)
            return
        }
        
        lastAudioURL = url

        let targetApp = pendingFrontmostApp

        do {
            let text = try await transcriptionService.transcribe(
                audioURL: url,
                language: settings.transcriptionLanguage
            )

            guard !text.isEmpty else {
                finishQuickMode(error: "Nothing was transcribed.")
                return
            }

            transcribedText = text
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)

            overlayWindowController.hide()
            mode = .idle

            // Paste into the original app
            if let app = targetApp {
                PasteSimulator.paste(into: app)
            }
            
            // Clean up the temp audio file after success
            if let audioURL = lastAudioURL {
                try? FileManager.default.removeItem(at: audioURL)
            }
            lastAudioURL = nil

        } catch {
            stateLogger.error("Transcription failed: \(error)")
            if let urlError = error as? URLError, urlError.code == .timedOut {
                canRetry = true
                finishQuickMode(error: "Request timed out.", delay: 10.0)
            } else {
                finishQuickMode(error: error.localizedDescription, delay: 2.0)
            }
        }
    }

    private func finishQuickMode(error: String, delay: TimeInterval = 2.0) {
        errorMessage = error
        mode = .idle
        scheduleOverlayDismiss(delay: delay)
    }

    private func scheduleOverlayDismiss(delay: TimeInterval = 2.0) {
        dismissTask?.cancel()
        dismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            
            self.overlayWindowController.hide()
            self.errorMessage = nil
            self.canRetry = false
            
            // Cleanup on dismiss
            if let url = self.lastAudioURL {
                try? FileManager.default.removeItem(at: url)
                self.lastAudioURL = nil
            }
        }
    }
    
    func retryTranscription() {
        guard canRetry, let url = lastAudioURL else { return }
        
        dismissTask?.cancel()
        dismissTask = nil
        canRetry = false
        errorMessage = nil
        mode = .processingQuick
        
        Task {
            await stopQuickRecording()
        }
    }

    // MARK: - Transform Mode

    func activateTransformMode() {
        guard mode == .idle else { return }
        stateLogger.info("activateTransformMode")
        waveformSamples = Array(repeating: 0, count: 60)
        errorMessage = nil
        canRetry = false
        lastAudioURL = nil
        dismissTask?.cancel()
        dismissTask = nil
        transcribedText = ""
        transformOutput = ""
        mode = .recordingTransform
        overlayWindowController.show()

        do {
            try recorder.startRecording()
        } catch {
            stateLogger.error("Failed to start recording for transform: \(error)")
            errorMessage = error.localizedDescription
            mode = .idle
            scheduleOverlayDismiss()
            return
        }

        // Auto-stop on silence
        recorder.onSilenceDetected = { [weak self] in
            guard self?.mode == .recordingTransform else { return }
            Task { await self?.stopTransformRecording() }
        }
    }

    func stopTransformRecording() async {
        guard mode == .recordingTransform || mode == .processingTransform else { return }
        stateLogger.info("stopTransformRecording")

        let audioURL = recorder.stopRecording()
        mode = .processingTransform

        guard let url = audioURL else {
            stateLogger.error("No audio URL from recorder (transform)")
            overlayWindowController.hide()
            mode = .idle
            return
        }
        
        lastAudioURL = url

        do {
            let text = try await transcriptionService.transcribe(
                audioURL: url,
                language: settings.transcriptionLanguage
            )
            transcribedText = text.isEmpty ? "" : text
            overlayWindowController.hide()
            mode = .transformWindowOpen
            transformWindowController.show()
            
            // Clean up the temp audio file after success
            if let au = lastAudioURL {
                try? FileManager.default.removeItem(at: au)
            }
            lastAudioURL = nil

        } catch {
            stateLogger.error("Transcription failed (transform): \(error)")
            
            if let urlError = error as? URLError, urlError.code == .timedOut {
                canRetry = true
                errorMessage = "Request timed out."
                mode = .idle
                scheduleOverlayDismiss(delay: 10.0)
            } else {
                errorMessage = error.localizedDescription
                mode = .idle
                scheduleOverlayDismiss(delay: 2.0)
            }
        }
    }
}
