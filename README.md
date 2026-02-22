# SHOUT — Something Handy Or U Type

A macOS menu bar app for global voice-to-text. Double-tap a modifier key to dictate anywhere — text is transcribed and pasted instantly.

---

## Requirements

- **macOS 15** (Sequoia) or later
- **Xcode 16** or later ([download free from the Mac App Store](https://apps.apple.com/app/xcode/id497799835))
- An **OpenAI API key** (for transcription via Whisper)
- An **Anthropic API key** (optional — only needed for Transform Mode / Claude presets)

---

## Installation

### 1. Clone the repo

```bash
git clone https://github.com/GoffAC/SHOUT.git
cd SHOUT/SHOUT
```

### 2. Open in Xcode

```bash
open SHOUT.xcodeproj
```

### 3. Set the development team

- In Xcode, select the **SHOUT** project in the sidebar
- Select the **SHOUT** target → **Signing & Capabilities**
- Under **Team**, choose your personal Apple ID (you don't need a paid account — a free Apple ID works)

### 4. Build and run

Press **Cmd+R** or click the ▶ button.

> **Important:** After the first build, quit the app from the menu bar, then relaunch it directly from Finder (not from Xcode) — the global hotkeys require running outside Xcode's debugger.
>
> To find the built app: In Xcode, right-click `SHOUT.app` in the Products group in the sidebar → **Show in Finder**, then double-click it to launch.

---

## First-time setup

1. Click the **mic icon** in the menu bar → **Preferences**
2. Grant **Microphone** access when prompted
3. Click **Grant Access** under Accessibility — this is required for global hotkeys to work
4. Enter your **OpenAI API key** in the API Keys section
5. Optionally enter your **Anthropic API key** for Transform Mode

---

## Usage

### Quick Mode — instant transcription

**Double-tap Right Command (⌘)**

1. Speak — a floating waveform overlay appears at the bottom of the screen
2. Stop speaking — SHOUT detects silence and automatically stops recording
3. The transcription is pasted directly into whatever app was active before you triggered it
4. Double-tap Right Command again while recording to stop early

### Transform Mode — AI-powered rewriting

**Double-tap Right Option (⌥)**

1. Speak your rough thoughts
2. SHOUT transcribes your speech and opens the Transform window
3. Click a preset (e.g. **Email**, **Clean Note**) to send the transcription to Claude
4. The polished output appears on the right and is auto-copied to your clipboard
5. Add your own presets via the **+** button — each preset has a name and a system prompt

---

## Troubleshooting

**Hotkeys not working after build**
- Make sure you launched the app from Finder, not from Xcode
- Open Preferences → check that Accessibility shows as granted
- If it still doesn't work: go to System Settings → Privacy & Security → Accessibility, remove SHOUT, then click Grant Access in Preferences again

**"SHOUT can't be opened because it is from an unidentified developer"**
- Right-click the app → **Open** → **Open** in the dialog
- This only needs to be done once

**Transcription is empty or wrong language**
- In Preferences, set the **Language** field to your language code (e.g. `en`, `fr`, `es`)
- Leave it blank for auto-detection

**Transform Mode window doesn't appear**
- Check that your Anthropic API key is entered correctly in Preferences
- The window may open behind other apps — check the Dock

---

## API key costs

- **Whisper** (OpenAI): ~$0.006 per minute of audio — extremely cheap for typical use
- **Claude** (Anthropic): ~$0.01–0.05 per Transform depending on text length

Both require a credit card on file with the respective provider but have no monthly minimums.

---

## License

MIT
