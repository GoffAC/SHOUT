# SHOUT — Technical Implementation Plan

## Context

SHOUT (Something Handy Or U Type) is a macOS menu bar app for global voice-to-text input. The user wants to build it from scratch using Swift + SwiftUI targeting macOS 15+. The PRD is fully specified. This plan covers the complete technical architecture and a phased build order so each milestone is independently testable.

### Key decisions:

Swift + SwiftUI, macOS 15 Sequoia minimum
OpenAI Whisper API for transcription
Anthropic Claude API for Transform Mode AI processing
Incremental 6-phase build (each phase produces working, runnable code)
No Mac App Store — direct download distribution (sandbox must be OFF for CGEventTap + AXUIElement)

## Project Setup

Xcode Project Settings
Template: macOS > App, Language: Swift, Interface: SwiftUI
Bundle ID: com.yourname.shout
Deployment target: macOS 15.0
Info.plist: LSUIElement = YES (hides Dock icon), NSMicrophoneUsageDescription
SHOUT.entitlements: com.apple.security.app-sandbox = false, com.apple.security.device.microphone = true
File Structure

SHOUT/
├── SHOUTApp.swift # @main + NSApplicationDelegateAdaptor
├── AppDelegate.swift # CGEventTap lifecycle
├── Core/
│ ├── HotkeyMonitor.swift # CGEventTap double-tap detection
│ ├── AudioRecorder.swift # AVAudioEngine + waveform + silence detection
│ └── PasteSimulator.swift # CGEvent Cmd+V simulation
├── Services/
│ ├── TranscriptionService.swift # Protocol + WhisperTranscriptionService
│ ├── ClaudeService.swift # Anthropic Claude API
│ └── KeychainService.swift # Keychain read/write
├── Models/
│ ├── AppState.swift # @MainActor central state machine (ObservableObject)
│ ├── AppSettings.swift # @AppStorage UserDefaults + Keychain API keys
│ ├── Preset.swift # Codable preset struct with defaults
│ └── TranscriptionResult.swift # History entry value type
├── Storage/
│ ├── PresetStore.swift # JSON CRUD in Application Support
│ └── HistoryStore.swift # Optional history persistence
├── Permissions/
│ └── PermissionsManager.swift # Mic + Accessibility check/request/poll
└── UI/
├── MenuBar/
│ ├── MenuBarView.swift # SwiftUI menu content
│ └── StatusItemController.swift # NSStatusItem icon state animation
├── QuickMode/
│ ├── RecordingOverlayWindow.swift # NSPanel (non-activating, floating)
│ └── RecordingOverlayView.swift # Waveform + state display
├── TransformMode/
│ ├── TransformWindow.swift # NSWindow + NSWindowDelegate
│ ├── TransformView.swift # 3-column HStack root
│ ├── TranscriptionPanel.swift # Left editable panel
│ ├── PresetToolbarPanel.swift # Center preset buttons + gear
│ └── OutputPanel.swift # Right editable panel + clipboard badge
├── Preferences/
│ └── PreferencesView.swift # Settings scene TabView
└── Components/
├── WaveformView.swift # Canvas bar graph animation
└── ClipboardBadgeView.swift # "Copied!" toast

## Core Architecture

App Lifecycle
@main SHOUTApp: App with @NSApplicationDelegateAdaptor(AppDelegate.self)
MenuBarExtra scene (SwiftUI menu content only)
Settings scene (Preferences, bound to Cmd+,)
NSStatusItem managed directly in AppDelegate for dynamic icon state control (MenuBarExtra does not expose this reliably)
Central State Machine — AppState
@MainActor final class AppState: ObservableObject singleton with:

enum Mode {
case idle
case recordingQuick, processingQuick
case recordingTransform, processingTransform, transformWindowOpen
}
@Published var mode: Mode
@Published var waveformSamples: [Float]
@Published var transcribedText: String
@Published var transformOutput: String
@Published var errorMessage: String?
@Published var isClipboardCopied: Bool
Owns all services (AudioRecorder, TranscriptionService, ClaudeService, PresetStore) and window controllers (created lazily).

## Data Models

Preset

struct Preset: Identifiable, Codable, Equatable {
var id: UUID; var name: String; var systemPrompt: String; var sortOrder: Int
}
Two defaults ship: Email and Clean Note (defined as Preset.defaultPresets).

AppSettings — @AppStorage for all prefs, Keychain for API keys
doubleTapWindowMs: Double = 400
silenceDetectionSeconds: Double = 1.5
whisperModel: String = "whisper-1"
transcriptionLanguage: String = "" (empty = auto)
launchAtLogin: Bool = false
historyEnabled: Bool = false
openAIKey: String? → Keychain key "openai_api_key"
anthropicKey: String? → Keychain key "anthropic_api_key"

## Phase-by-Phase Plan

### Phase 1 — Project Shell, Menu Bar, Permissions

Deliverable: App runs with no Dock icon, menu bar icon visible, permissions onboarding working.

Create Xcode project with settings above; configure entitlements + Info.plist
Implement SHOUTApp.swift with MenuBarExtra + Settings scenes
Create NSStatusItem in AppDelegate for icon control; 3 template image states: mic.circle (idle), waveform.circle.fill (recording), arrow.clockwise.circle (processing)
Build MenuBarView with: Open Preferences, separator, Quit
Build PermissionsManager: mic via AVCaptureDevice.requestAccess, accessibility via AXIsProcessTrusted() with 2-second polling timer until granted
First-launch onboarding sheet explaining mic + accessibility requirements with "Grant Access" buttons
Key API: AVCaptureDevice.requestAccess, AXIsProcessTrusted(), SMAppService (launch at login), NSStatusBar.system.statusItem

### Phase 2 — Global Hotkey Detection

Deliverable: Double-tap Right Command and Right Option reliably detected; events pass through normally.

Implement HotkeyMonitor using CGEventTapCreate at .cgSessionEventTap, passive mode (.defaultTap)
Listen only for keyDown events
Right Command keycode: 54 (0x36), Right Option keycode: 61 (0x3D) — identified by keycode, not flags
Double-tap logic: store lastTapTime per key; if next tap within doubleTapWindowMs, fire trigger callback; always pass event through via Unmanaged.passRetained(event)
Guard: only trigger if event.flags.intersection([.maskCommand, .maskOption, .maskShift, .maskControl]) == .maskCommand (or .maskAlternate for Option) — prevents interference with Cmd+key combos
Critical: Handle kCGEventTapDisabledByTimeout in the callback — immediately call CGEventTapEnable(tap, true) to re-enable
Start/stop tap in AppDelegate.applicationDidFinishLaunching/applicationWillTerminate
Poll AXIsProcessTrusted() and auto-start tap when accessibility is granted
Key pitfall: CGEventTap callback is a C free function — pass self via userInfo as Unmanaged.passRetained. All AppState calls must use DispatchQueue.main.async.

### Phase 3 — Audio Recording, Waveform, Whisper API

Deliverable: Record audio, display live waveform, detect silence, transcribe via Whisper.

AudioRecorder using AVAudioEngine.inputNode.installTap(onBus:bufferSize:format:)
Write audio to temp .wav file (PCM, avoids format conversion) in FileManager.default.temporaryDirectory
Compute RMS per buffer using vDSP_measqv (Accelerate framework) for waveform samples + silence detection
Silence detection: Timer fires after silenceDetectionSeconds of consecutive sub-threshold audio; calls onSilenceDetected callback
WaveformView: Canvas-based bar graph of rolling RMS samples (60 bars, updated on each buffer)
WhisperTranscriptionService: multipart/form-data URLSession POST to https://api.openai.com/v1/audio/transcriptions; delete audio file in defer block regardless of success/failure
KeychainService: SecItemAdd/SecItemCopyMatching/SecItemDelete with service "com.yourname.shout"
Key pitfall: Hardware audio format may be 44100Hz stereo; Whisper works best at 16kHz mono. Record as WAV with AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1 — AVAudioEngine handles the hardware resampling automatically when you specify the tap format.

### Phase 4 — Quick Mode End-to-End

Deliverable: Full Quick Mode: hotkey → floating overlay → waveform → transcribe → paste into active app → dismiss.

RecordingOverlayWindowController: NSPanel with .borderless | .nonactivatingPanel style, .floating window level, canJoinAllSpaces, positioned bottom-center of main screen
Show with window?.orderFrontRegardless() (never makeKeyAndOrderFront — must not steal focus)
Critical: Capture NSWorkspace.shared.frontmostApplication inside the hotkey callback (before any window appears), store on AppState
AppState.activateQuickMode() flow:
Show overlay (non-activating → frontmost app unchanged)
recorder.startRecording()
On silence or second double-tap: stopQuickRecording()
stopQuickRecording() flow:
mode = .processingQuick
recorder.stopRecording() → audio URL
transcriptionService.transcribe(audioURL:language:) → text
NSPasteboard.general.setString(text, forType: .string)
pasteSimulator.pasteIntoApp(frontmostApp) — re-activate target app, then post CGEvent Cmd+V after 50ms delay
Dismiss overlay, mode = .idle
Error handling: show error text inline in overlay for 2 seconds, then dismiss
PasteSimulator: Re-activate target app via app.activate(options: .activateIgnoringOtherApps), then post CGEvent(keyboardEventSource:virtualKey:9 keyDown:true) with .maskCommand flags after 100ms delay.

### Phase 5 — Transform Mode, Preset System, Claude API

Deliverable: Transform window opens after recording, preset buttons process text via Claude, output auto-copied.

PresetStore: load/save JSON at ~/Library/Application Support/SHOUT/presets.json; seed Preset.defaultPresets on first launch; support add/delete/reorder (updates sortOrder)
TransformWindowController: standard NSWindow, centered, 900×600 min, NSWindowDelegate to reset mode = .idle on close
TransformView: HStack with Divider() separators:
Left: TextEditor bound to state.transcribedText
Center (fixed 140pt width): ScrollView of preset buttons + bottom row of + and gear buttons
Right: TextEditor bound to state.transformOutput + "Copied!" badge overlay
Preset buttons: tap → ClaudeService.transform(text:systemPrompt:) → update transformOutput → auto-copy to clipboard → flash "Copied!" badge for 2 seconds
AddPresetSheet: .sheet with name + multiline system prompt fields, Save/Cancel
Right-click context menu on preset buttons for Delete
ClaudeService: POST to https://api.anthropic.com/v1/messages, headers: x-api-key, anthropic-version: 2023-06-01, body: {model: "claude-opus-4-6", max_tokens: 4096, system: ..., messages: [{role: user, content: ...}]}
AppState.activateTransformMode(): record audio → transcribe → open Transform window with text pre-filled in left panel
Preset drag-to-reorder: Use SwiftUI List with .onMove modifier calling presetStore.move(from:to:).

### Phase 6 — Preferences, Polish, Launch at Login

Deliverable: Full preferences window, Keychain-backed API keys, launch at login, icon state animation.

PreferencesView using Settings scene (auto-binds Cmd+,):
Tab 1 "API Keys": SecureField for OpenAI + Anthropic keys (draft state, save to Keychain on .onSubmit); Whisper model picker; language picker
Tab 2 "Hotkeys": Slider for double-tap window (200–600ms) + silence detection (0.5–5s)
Tab 3 "General": Launch at login toggle, history toggle
Launch at login: SMAppService.mainApp.register()/unregister() (macOS 13+ — no helper app needed)
StatusItemController: idle = mic.circle; recording = alternating waveform.circle / waveform.circle.fill on 0.7s Timer; processing = arrow.clockwise.circle
On-first-launch permissions onboarding polish
Temp file cleanup in applicationDidFinishLaunching (scan for orphaned recordings)
Notarization setup: hardened runtime, xcrun notarytool submit workflow

## Critical Pitfalls Summary

Risk Mitigation
CGEventTap disabled by timeout Handle kCGEventTapDisabledByTimeout in callback; call CGEventTapEnable immediately
Frontmost app capture race Capture in the hotkey callback thread, store before any window is shown
Audio format mismatch Tap with explicit 16kHz mono format; AVAudioEngine handles hardware resampling
Accessibility permission — no callback Poll AXIsProcessTrusted() every 2s via Timer until granted
Sandbox blocks CGEventTap + AX com.apple.security.app-sandbox = false — distribute direct, not App Store
Swift 6 concurrency — audio thread All UI updates via Task { @MainActor in ... }; AppState fully @MainActor
Dynamic menu bar icon Manage NSStatusItem directly in AppDelegate, not via MenuBarExtra image param

## Verification (Per Phase)

Phase 1: App launches, no Dock icon, menu bar icon appears, permissions alert shown, mic + accessibility granted
Phase 2: Add debug print in hotkey callbacks; confirm double-tap fires, single tap doesn't, Cmd+Z doesn't trigger, key events pass through to other apps
Phase 3: Record audio, check temp .wav file created and valid; Whisper returns text; file deleted after call
Phase 4: Open TextEdit, trigger Quick Mode, dictate text, confirm it appears pasted in TextEdit; test with VS Code, Safari, Terminal
Phase 5: Transform window opens with transcribed text; select Email preset; Claude output appears in right panel; output auto-copied to clipboard
Phase 6: Preferences opens with Cmd+,; API keys survive app restart (Keychain); launch at login persists across reboot; menu bar icon animates during recording
