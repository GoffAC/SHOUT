# SHOUT — Product Requirements Document

S.H.O.U.T = Something handy or U type

## Overview

SHOUT is a lightweight macOS menu bar application that enables voice-to-text input anywhere on the system, triggered entirely by keyboard. It has two modes: a quick transcription mode that types directly into the active application, and a transform mode that lets the user process speech through AI presets before using the output.

---

## Trigger Behaviour

**Quick Mode** is activated by double-tapping the right Command key. The two taps must occur within a configurable window (default 400ms) to register as intentional. A single tap, or taps outside the time window, should be ignored entirely and passed through to the system as normal.

**Transform Mode** is activated by double-tapping the right Option key, using the same timing logic.

Both triggers should only fire when no text input modifier state is active — i.e. if the user is already holding a modifier key combination, the double-tap should not fire VoiceType.

---

## Quick Mode Flow

1. Double-tap Right Command is detected
2. A small, unobtrusive floating window appears — anchored near the bottom-centre of the screen, always on top
3. The window shows a live waveform visualisation of the microphone input and a subtle recording indicator
4. Recording begins immediately on trigger — no extra button press required
5. The user speaks, then either double-taps Right Command again to stop, or silence is detected for a configurable duration (default 1.5s) which auto-stops recording
6. The floating window transitions to a brief "processing" state with a spinner or animation
7. The transcribed text is placed directly into the clipboard and then pasted (via simulated Cmd+V) into whichever application was in focus at the time the trigger was fired
8. The floating window disappears
9. If an error occurs at any stage, the floating window shows a brief inline error message before dismissing

---

## Transform Mode Flow

1. Double-tap Right Option is detected
2. Focus is captured and a full transform window opens (details below)
3. Recording begins immediately, same waveform display as Quick Mode
4. User stops recording via double-tap Right Option again, or via silence detection
5. Transcription runs and the resulting text populates the left panel of the transform window
6. The user selects a preset or edits the transcribed text manually before processing
7. On preset selection, the transcribed text is sent to the configured AI model with the preset's system prompt
8. The AI output populates the right panel
9. The right panel content is automatically copied to clipboard
10. The user can re-run with a different preset, edit either panel manually, or dismiss the window

---

## Transform Window Layout

The window is a horizontally divided three-column layout:

**Left panel — Transcription** Displays the raw transcribed text. Fully editable by the user before or after processing. If the user edits this text and re-runs a preset, the edited version is used as input.

**Centre column — Controls** Contains the preset buttons, stacked vertically. Each preset displays its name. Below the presets is a small `+` button to add a new preset. There is also a settings/gear icon at the bottom for accessing app preferences. The centre column is narrow — it is a toolbar, not a content area.

**Right panel — Output** Displays the AI-processed output. Fully editable. Any time this panel is populated or updated, its content is automatically synced to the clipboard. A subtle visual indicator confirms when the clipboard has been updated.

---

## Preset System

Each preset consists of a name and a system prompt. The system prompt defines how the AI should transform the transcribed input. Two presets ship by default:

**Email** — instructs the AI to take the transcribed speech and rewrite it as a clean, professional email with appropriate greeting, structure, and sign-off, inferring the recipient context where possible from the content.

**Clean Note** — instructs the AI to take the transcribed speech and rewrite it as a clear, well-structured note or summary, removing filler words, false starts, and conversational noise while preserving all meaning.

Users can add new presets by clicking the `+` button, which opens a small sheet asking for a preset name and a prompt. Presets are stored locally in a JSON file and persist between sessions. Presets can be reordered by drag and drop, and deleted via a right-click context menu.

---

## Transcription Engine

The default transcription provider is the OpenAI Whisper API. Audio is recorded locally, then the file is POSTed to the Whisper endpoint and the returned text is used. The API key is entered once in preferences and stored in the system Keychain.

The transcription provider is abstracted behind a protocol so that alternative engines can be added in future — for example a locally-running Whisper model, or a different cloud provider — without changing the rest of the app logic.

Language can be set in preferences (default: auto-detect).

---

## Menu Bar Presence

VoiceType lives in the menu bar and has no Dock icon. The menu bar icon provides a visual indicator of current state — idle, recording, or processing. Clicking the menu bar icon opens a minimal dropdown with options to open preferences, view recent transcriptions, and quit the app.

---

## Permissions & Privacy

On first launch, the app requests the following permissions and explains clearly why each is needed:

- **Microphone access** — required for recording
- **Accessibility access** — required to detect the trigger keystrokes globally and to paste into other applications

No audio or transcription data is stored beyond the current session unless the user explicitly enables a history feature in preferences. Audio files sent to Whisper are deleted from local disk immediately after the API response is received.

---

## Preferences

A clean, native preferences window covers the following settings:

- OpenAI API key (stored in Keychain)
- Transcription model selection (initially just Whisper options — whisper-1 to start)
- Language preference for transcription
- Double-tap timing window (default 400ms, adjustable 200–600ms)
- Silence detection duration (default 1.5s, adjustable 0.5–5s)
- Whether to launch at login
- Option to enable a recent transcriptions history (off by default)
- Anthracite background with white text colouring

---

## Out of Scope for V1

- Windows or Linux support
- Local on-device Whisper inference
- Team or cloud sync features
- Any kind of voice command or wake word detection
- Speaker identification
