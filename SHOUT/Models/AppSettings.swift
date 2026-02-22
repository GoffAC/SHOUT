//
//  AppSettings.swift
//  SHOUT
//

import Foundation
internal import SwiftUI

@MainActor
final class AppSettings {
    static let shared = AppSettings()

    @AppStorage("doubleTapWindowMs") var doubleTapWindowMs: Double = 400
    @AppStorage("silenceDetectionSeconds") var silenceDetectionSeconds: Double = 1.5
    @AppStorage("whisperModel") var whisperModel: String = "whisper-1"
    @AppStorage("transcriptionLanguage") var transcriptionLanguage: String = ""
    @AppStorage("launchAtLogin") var launchAtLogin: Bool = false
    @AppStorage("historyEnabled") var historyEnabled: Bool = false
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding: Bool = false

    var openAIKey: String? {
        get { KeychainService.load(key: "openai_api_key") }
        set { KeychainService.save(key: "openai_api_key", value: newValue ?? "") }
    }

    var anthropicKey: String? {
        get { KeychainService.load(key: "anthropic_api_key") }
        set { KeychainService.save(key: "anthropic_api_key", value: newValue ?? "") }
    }

    private init() {}
}
