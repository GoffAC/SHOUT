//
//  ClaudeService.swift
//  SHOUT
//
//  Calls the Anthropic Claude API to transform transcribed text using a preset system prompt.
//

import Foundation
import OSLog

private let claudeLogger = Logger(subsystem: "goffac.SHOUT", category: "ClaudeService")

// MARK: - Errors

enum ClaudeError: LocalizedError {
    case missingAPIKey
    case httpError(statusCode: Int, body: String)
    case decodingError
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "No Anthropic API key configured. Add one in Preferences → API Keys."
        case .httpError(let code, let body):
            return "Claude API error \(code): \(body)"
        case .decodingError:
            return "Could not decode Claude API response."
        case .emptyResponse:
            return "Claude returned an empty response."
        }
    }
}

// MARK: - Service

final class ClaudeService {

    func transform(text: String, systemPrompt: String) async throws -> String {
        guard let apiKey = AppSettings.shared.anthropicKey else {
            throw ClaudeError.missingAPIKey
        }

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": "claude-opus-4-6",
            "max_tokens": 4096,
            "system": systemPrompt,
            "messages": [
                ["role": "user", "content": text]
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        claudeLogger.info("Sending to Claude: \(text.prefix(80))…")

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let body = String(data: data, encoding: .utf8) ?? ""
            claudeLogger.error("Claude API HTTP \(http.statusCode): \(body)")
            throw ClaudeError.httpError(statusCode: http.statusCode, body: body)
        }

        // Decode: {"content": [{"type": "text", "text": "..."}]}
        struct Content: Decodable { let type: String; let text: String }
        struct ClaudeResponse: Decodable { let content: [Content] }

        guard let decoded = try? JSONDecoder().decode(ClaudeResponse.self, from: data) else {
            claudeLogger.error("Failed to decode Claude response")
            throw ClaudeError.decodingError
        }

        let result = decoded.content
            .filter { $0.type == "text" }
            .map(\.text)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !result.isEmpty else { throw ClaudeError.emptyResponse }

        claudeLogger.info("Claude response: \"\(result.prefix(80))\"")
        return result
    }
}
