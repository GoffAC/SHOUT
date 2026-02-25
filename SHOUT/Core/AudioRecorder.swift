//
//  AudioRecorder.swift
//  SHOUT
//
//  Records audio via AVAudioEngine. Taps at the hardware format, converts
//  to 16 kHz mono PCM (optimal for Whisper) using AVAudioConverter before
//  writing to disk. All UI callbacks are dispatched to the main thread.
//

import AVFoundation
import Accelerate
import OSLog

private let arLogger = Logger(subsystem: "goffac.SHOUT", category: "AudioRecorder")

// NOT @MainActor — the audio tap runs on a private audio thread.
// All main-thread work is explicitly dispatched below.
final class AudioRecorder {

    // MARK: - Callbacks (called on main thread)

    var onWaveformSample: ((Float) -> Void)?
    var onSilenceDetected: (() -> Void)?

    // MARK: - Private state

    private var engine: AVAudioEngine?
    private var converter: AVAudioConverter?
    private var audioFile: AVAudioFile?
    private var outputURL: URL?

    private var silenceTimer: Timer?
    private let silenceThreshold: Float = 0.01

    // Written only from audio thread, read from main — use a simple atomic flag
    private var _isRecording = false
    var isRecording: Bool { _isRecording }

    // MARK: - Start / Stop (call from main thread)

    @discardableResult
    func startRecording() throws -> URL {
        guard !_isRecording else {
            arLogger.warning("Already recording — ignoring")
            return outputURL!
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("wav")

        // Target: 16 kHz mono float32 — ideal for Whisper
        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16_000,
            channels: 1,
            interleaved: false
        )!

        // Initialize engine only when an active recording starts
        let newEngine = AVAudioEngine()
        let inputNode = newEngine.inputNode
        let hwFormat = inputNode.outputFormat(forBus: 0)
        arLogger.info("Hardware format: \(hwFormat.sampleRate) Hz, \(hwFormat.channelCount) ch")

        guard let conv = AVAudioConverter(from: hwFormat, to: targetFormat) else {
            throw RecorderError.converterSetupFailed
        }

        let newAudioFile = try AVAudioFile(forWriting: url, settings: targetFormat.settings)

        // Tap at the hardware format — never specify a different format here on macOS
        inputNode.installTap(onBus: 0, bufferSize: 4096, format: hwFormat) { [weak self] buffer, _ in
            self?.processTapBuffer(buffer, targetFormat: targetFormat)
        }

        do {
            try newEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            throw error
        }
        
        // Only commit state variables upon complete success
        self.engine = newEngine
        self.converter = conv
        self.audioFile = newAudioFile
        self.outputURL = url
        self._isRecording = true
        
        arLogger.info("Recording started → \(url.lastPathComponent)")
        return url
    }

    func stopRecording() -> URL? {
        guard _isRecording else { return nil }
        _isRecording = false

        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil // Triggers deallocation and releases the audio interface
        
        audioFile = nil   // flushes + closes the file
        converter = nil

        DispatchQueue.main.async { [weak self] in
            self?.silenceTimer?.invalidate()
            self?.silenceTimer = nil
        }

        arLogger.info("Recording stopped → \(self.outputURL?.lastPathComponent ?? "nil")")
        return outputURL
    }

    // MARK: - Audio tap (runs on audio thread)

    private func processTapBuffer(_ buffer: AVAudioPCMBuffer, targetFormat: AVAudioFormat) {
        guard let conv = converter, let audioFile else { return }

        // Compute RMS on the raw (hardware-format) buffer for waveform display
        let rms = computeRMS(buffer)
        let normalized = min(rms * 10, 1.0)

        // Convert to 16 kHz mono
        let frameCapacity = AVAudioFrameCount(
            Double(buffer.frameLength) * targetFormat.sampleRate / buffer.format.sampleRate + 1
        )
        guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: frameCapacity) else { return }

        var consumedAll = false
        var inputBuffer: AVAudioPCMBuffer? = buffer
        let status = conv.convert(to: converted, error: nil) { _, outStatus in
            if consumedAll {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumedAll = true
            outStatus.pointee = .haveData
            return inputBuffer
        }

        if status != .error && converted.frameLength > 0 {
            try? audioFile.write(from: converted)
        }

        // UI callbacks on main thread
        DispatchQueue.main.async { [weak self] in
            guard let self, self._isRecording else { return }
            self.onWaveformSample?(normalized)
            self.handleSilence(rms: rms)
        }
    }

    private func computeRMS(_ buffer: AVAudioPCMBuffer) -> Float {
        // Average RMS across all channels
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameCount = vDSP_Length(buffer.frameLength)
        var rmsSum: Float = 0
        for ch in 0..<Int(buffer.format.channelCount) {
            var rms: Float = 0
            vDSP_measqv(channelData[ch], 1, &rms, frameCount)
            rmsSum += sqrt(rms)
        }
        return rmsSum / Float(max(buffer.format.channelCount, 1))
    }

    // MARK: - Silence detection (main thread)

    private func handleSilence(rms: Float) {
        let windowSecs = AppSettings.shared.silenceDetectionSeconds

        if rms < silenceThreshold {
            if silenceTimer == nil {
                silenceTimer = Timer.scheduledTimer(withTimeInterval: windowSecs, repeats: false) { [weak self] _ in
                    arLogger.info("Silence detected — triggering callback")
                    self?.silenceTimer = nil
                    self?.onSilenceDetected?()
                }
            }
        } else {
            silenceTimer?.invalidate()
            silenceTimer = nil
        }
    }
}

// MARK: - Errors

enum RecorderError: LocalizedError {
    case converterSetupFailed

    var errorDescription: String? {
        "Could not set up audio format converter. Check microphone permissions."
    }
}
