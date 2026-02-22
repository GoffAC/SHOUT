//
//  Preset.swift
//  SHOUT
//

import Foundation

struct Preset: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var systemPrompt: String
    var sortOrder: Int

    init(id: UUID = UUID(), name: String, systemPrompt: String, sortOrder: Int) {
        self.id = id
        self.name = name
        self.systemPrompt = systemPrompt
        self.sortOrder = sortOrder
    }

    // MARK: - Built-in defaults

    static let defaultPresets: [Preset] = [
        Preset(
            name: "Email",
            systemPrompt: """
                You are an expert email editor. The user will give you a rough spoken transcription. \
                Rewrite it as a clear, professional email. Fix grammar, remove filler words, and \
                structure it with appropriate paragraphs. Output only the cleaned email body — no subject line.
                """,
            sortOrder: 0
        ),
        Preset(
            name: "Clean Note",
            systemPrompt: """
                The user will give you a rough spoken transcription. Clean it up into a concise, \
                well-structured note. Fix grammar and punctuation, remove filler words (um, uh, like), \
                and preserve the meaning. Output only the cleaned note text.
                """,
            sortOrder: 1
        )
    ]
}
