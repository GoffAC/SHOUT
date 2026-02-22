//
//  TranscriptionService.swift
//  SHOUT
//
//  Protocol + Whisper implementation for audio transcription.
//

import Foundation
import OSLog

private let tsLogger = Logger(subsystem: "goffac.SHOUT", category: "TranscriptionService")

// MARK: - Protocol

protocol TranscriptionService {
    /// Transcribe the audio file at the given URL.
    /// The implementation is responsible for deleting the file when done.
    func transcribe(audioURL: URL, language: String) async throws -> String
}

// MARK: - Errors

enum TranscriptionError: LocalizedError {
    case missingAPIKey
    case httpError(statusCode: Int, body: String)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "No OpenAI API key configured. Add one in Preferences → API Keys."
        case .httpError(let code, let body):
            return "Whisper API error \(code): \(body)"
        case .decodingError:
            return "Could not decode Whisper API response."
        }
    }
}

// MARK: - Whisper Implementation

final class WhisperTranscriptionService: TranscriptionService {

    func transcribe(audioURL: URL, language: String) async throws -> String {
        defer {
            try? FileManager.default.removeItem(at: audioURL)
            tsLogger.debug("Deleted temp audio file: \(audioURL.lastPathComponent)")
        }

        guard let apiKey = AppSettings.shared.openAIKey else {
            throw TranscriptionError.missingAPIKey
        }

        let model = AppSettings.shared.whisperModel

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let audioData = try Data(contentsOf: audioURL)
        var body = Data()

        // -- model field
        body.appendFormField(name: "model", value: model, boundary: boundary)

        // -- language field (optional — empty string means auto-detect)
        if !language.isEmpty {
            body.appendFormField(name: "language", value: language, boundary: boundary)
        }

        // -- file field
        body.appendFormField(
            name: "file",
            filename: audioURL.lastPathComponent,
            mimeType: "audio/wav",
            data: audioData,
            boundary: boundary
        )

        // Final boundary
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        tsLogger.info("Sending \(audioData.count) bytes to Whisper API (model=\(model))")

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let body = String(data: data, encoding: .utf8) ?? ""
            tsLogger.error("Whisper API HTTP \(http.statusCode): \(body)")
            throw TranscriptionError.httpError(statusCode: http.statusCode, body: body)
        }

        struct WhisperResponse: Decodable { let text: String }
        guard let decoded = try? JSONDecoder().decode(WhisperResponse.self, from: data) else {
            tsLogger.error("Failed to decode Whisper response: \(String(data: data, encoding: .utf8) ?? "")")
            throw TranscriptionError.decodingError
        }

        let text = decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
        tsLogger.info("Transcription complete: \"\(text.prefix(80))\"")
        return text
    }
}

// MARK: - Multipart helpers

private extension Data {
    mutating func appendFormField(name: String, value: String, boundary: String) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
        append("\(value)\r\n".data(using: .utf8)!)
    }

    mutating func appendFormField(
        name: String,
        filename: String,
        mimeType: String,
        data fileData: Data,
        boundary: String
    ) {
        append("--\(boundary)\r\n".data(using: .utf8)!)
        append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        append(fileData)
        append("\r\n".data(using: .utf8)!)
    }
}
