//
//  PreferencesView.swift
//  SHOUT
//

internal import SwiftUI
import ServiceManagement
import OSLog

private let prefsLogger = Logger(subsystem: "goffac.SHOUT", category: "PreferencesView")

struct PreferencesView: View {
    @Environment(AppState.self) private var state
    @Environment(PermissionsManager.self) private var permissions

    var body: some View {
        TabView {
            permissionsTab
                .tabItem { Label("Setup", systemImage: "lock.shield") }

            apiKeysTab
                .tabItem { Label("API Keys", systemImage: "key") }

            hotkeysTab
                .tabItem { Label("Hotkeys", systemImage: "keyboard") }

            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 480, height: 360)
        .padding()
    }

    // MARK: - Permissions / Setup Tab

    private var permissionsTab: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Permissions")
                .font(.title2)
                .bold()

            Text("SHOUT requires two permissions to work. Tap the button next to each one to grant access.")
                .foregroundStyle(.secondary)

            permissionRow(
                title: "Microphone",
                description: "Required to record your voice.",
                granted: permissions.hasMicrophoneAccess,
                action: { Task { await permissions.requestMicrophone() } }
            )

            permissionRow(
                title: "Accessibility",
                description: "Required to detect global hotkeys and paste text into other apps.",
                granted: permissions.hasAccessibilityAccess,
                action: { permissions.requestAccessibility() }
            )

            if permissions.allPermissionsGranted {
                Label("All permissions granted. You're ready to use SHOUT.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }

            Spacer()
        }
        .padding()
    }

    private func permissionRow(
        title: String,
        description: String,
        granted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(granted ? .green : .secondary)
                .font(.title2)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                Text(description).foregroundStyle(.secondary).font(.caption)
            }

            Spacer()

            if !granted {
                Button("Grant Access", action: action)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary))
    }

    // MARK: - API Keys Tab

    @State private var openAIKeyDraft: String = ""
    @State private var anthropicKeyDraft: String = ""

    private var apiKeysTab: some View {
        Form {
            Section("OpenAI (Whisper — Transcription)") {
                SecureField("API Key", text: $openAIKeyDraft)
                    .onAppear { openAIKeyDraft = AppSettings.shared.openAIKey ?? "" }

                APIKeysPicker()
            }

            Section("Anthropic (Claude — Transform Mode)") {
                SecureField("API Key", text: $anthropicKeyDraft)
                    .onAppear { anthropicKeyDraft = AppSettings.shared.anthropicKey ?? "" }
            }

            Section {
                Button("Save API Keys") {
                    AppSettings.shared.openAIKey = openAIKeyDraft
                    AppSettings.shared.anthropicKey = anthropicKeyDraft
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }

    // MARK: - Hotkeys Tab

    @AppStorage("doubleTapWindowMs") private var doubleTapWindowMs: Double = 400
    @AppStorage("silenceDetectionSeconds") private var silenceDetectionSeconds: Double = 1.5

    private var hotkeysTab: some View {
        Form {
            Section("Trigger Timing") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Double-tap window: \(Int(doubleTapWindowMs))ms")
                    Slider(value: $doubleTapWindowMs, in: 200...600, step: 50)
                    Text("How quickly you must tap the key twice to trigger SHOUT.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Silence detection: \(String(format: "%.1f", silenceDetectionSeconds))s")
                    Slider(value: $silenceDetectionSeconds, in: 0.5...5, step: 0.5)
                    Text("How long silence is detected before recording stops automatically.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Hotkeys") {
                LabeledContent("Quick Mode") {
                    Text("Double-tap Right ⌘").foregroundStyle(.secondary)
                }
                LabeledContent("Transform Mode") {
                    Text("Double-tap Right ⌥").foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }

    // MARK: - General Tab

    @AppStorage("launchAtLogin") private var launchAtLogin: Bool = false
    @AppStorage("historyEnabled") private var historyEnabled: Bool = false

    private var generalTab: some View {
        Form {
            Section {
                Toggle("Launch SHOUT at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        configureLaunchAtLogin(enabled: enabled)
                    }

                Toggle("Save transcription history", isOn: $historyEnabled)
                    .help("Keeps a log of recent transcriptions accessible from the menu bar.")
            }

            Section("About") {
                LabeledContent("Version") {
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }

    private func configureLaunchAtLogin(enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
                prefsLogger.info("Registered for launch at login")
            } else {
                try SMAppService.mainApp.unregister()
                prefsLogger.info("Unregistered from launch at login")
            }
        } catch {
            prefsLogger.error("Launch at login failed: \(error)")
        }
    }
}

// Extracted to avoid referencing @AppStorage bindings inside a computed property
private struct APIKeysPicker: View {
    @AppStorage("whisperModel") private var whisperModel: String = "whisper-1"
    @AppStorage("transcriptionLanguage") private var transcriptionLanguage: String = ""

    var body: some View {
        Picker("Model", selection: $whisperModel) {
            Text("whisper-1").tag("whisper-1")
        }
        Picker("Language", selection: $transcriptionLanguage) {
            Text("Auto-detect").tag("")
            Text("English").tag("en")
            Text("Spanish").tag("es")
            Text("French").tag("fr")
            Text("German").tag("de")
            Text("Japanese").tag("ja")
            Text("Chinese").tag("zh")
        }
    }
}
