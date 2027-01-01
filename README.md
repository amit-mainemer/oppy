# Oppy

**[Meet Oppy and play his tidying game](https://amit-mainemer.github.io/oppy/)**

A tiny open-source AI agent that lives at the top center of your screen. Talk to it, and it opens apps, types, browses, runs commands and clicks around, then answers in one short line on screen.

- **Bring your own models.** Speech-to-text and LLM are any OpenAI-compatible endpoint: LiteLLM, Ollama, LM Studio, OpenAI, OpenRouter, speaches, Groq…
- **Fully local option.** The *full* build bundles whisper.cpp + a model, so speech never leaves your Mac.
- **Sees your screen.** Takes a screenshot only when a request needs it, so it can click what it sees.
- **Safe by default.** Risky actions (`rm`, `sudo`, `kill`, force-push, deleting via AppleScript…) ask first.
- **Hands-free.** Say "Hey Oppy" and keep talking. The name is detected on your Mac, never in the cloud.
- **Finds anything.** Searches your whole Mac through Spotlight.
- **Finishes long tasks.** He writes himself a checklist, searches and reads the web, and keeps going for up to 30 actions. Change the limit in Settings.
- **Remembers.** Today's conversation and your lasting preferences survive restarts.
- **Quiet.** It never talks back: short replies in a speech bubble, plus small robot chirps you can turn off.

## Install

For Apple silicon Macs with macOS 13 or later.

**Disk image:** download [Oppy.dmg](https://github.com/amit-mainemer/oppy/releases/latest/download/Oppy.dmg), open it and drag Oppy to Applications.

**Homebrew:**

```bash
brew tap amit-mainemer/oppy https://github.com/amit-mainemer/oppy
brew install --cask amit-mainemer/oppy/oppy
```

Oppy isn't notarized by Apple, so macOS blocks him the first time. Open him once, then go to System Settings → Privacy & Security and click **Open Anyway**. After an update, macOS may ask for his permissions again.

Both include whisper.cpp and the English `base.en` model, so speech works offline. For Hebrew and other languages, download a multilingual model in Settings → Speech. `Oppy-lite.zip` on the [Releases](../../releases) page leaves them out.

## Use

| Action | How |
|---|---|
| Talk hands-free | "Hey Oppy, open my project in VS Code" |
| Keep talking | After a reply he keeps listening, no wake word needed. Say "Bye Oppy" or press Stop to end. |
| Talk | `⌥ Space` or click the robot. Stops when you go quiet. |
| Type a command | `⇧⌥ Space` or right-click → Type a command |
| Stop | The Stop button in the bubble, `Esc`, or click the robot while it works |
| Move | Drag the robot. It returns to the top center next time it wakes. |
| Cost | Right-click the robot to see about how much today's AI calls cost. |
| Debug | Right-click → Show today's transcript: what he heard, each tool he used and its result. Kept 7 days on your Mac. |
| Settings | Menu-bar cloud icon → Settings |

Examples: *"open Safari and go to github"*, *"how much disk space do I have"*, *"write a haiku in Notes"*, *"mute the volume"*.

## What it can do

- Open apps and sites, type, click, run commands and AppleScript
- Read, write, edit and search files, and open projects in VS Code, Cursor, Windsurf or Xcode
- Make tables: "open Excel and list my expenses" creates a CSV and opens it in Excel or Numbers
- Read the current browser tab. In Chrome-based browsers, first turn on View → Developer → Allow JavaScript from Apple Events

## Memory

Stored in `~/Library/Application Support/Oppy/memory`. View, edit or clear it in Settings → Memory.

- **Today:** what you asked and what was done. Long days are summarized, and days are deleted after a week.
- **Lasting:** preferences and facts you state. Say "remember…" or "forget…".

Relevant memory is sent to your model with each request. Text that looks like a password or key is filtered out on a best-effort basis.

## Setup

The first launch opens a guided setup. Everything is also in Settings.

1. **Permissions** (Settings → Permissions): Microphone, Speech Recognition (wake word), Accessibility (typing/clicking), Screen Recording (vision). Automation prompts appear per app.
2. **Speech** (Settings → Speech):
   - *Local whisper.cpp*: bundled in the full build; download extra models in-app.
   - *Endpoint*: e.g. `http://localhost:8000/v1/audio/transcriptions` (speaches) or `http://localhost:4000/v1/audio/transcriptions` (LiteLLM).
3. **Model** (Settings → Model): base URL + model + key. Must support **tool calling and images**.

| Provider | Base URL |
|---|---|
| LiteLLM | `http://localhost:4000/v1` |
| Ollama | `http://localhost:11434/v1` |
| LM Studio | `http://localhost:1234/v1` |
| OpenAI | `https://api.openai.com/v1` |
| Google Gemini | `https://generativelanguage.googleapis.com/v1beta/openai` |
| OpenRouter | `https://openrouter.ai/api/v1` |

### Free models

Settings → Model → **Use a free model**:

- **Gemma 4 on this Mac:** private, no limits, no key. Install [Ollama](https://ollama.com/download/mac), then click Download (6.6 to 8 GB, chosen by your Mac's memory).
- **OpenRouter or Google Gemini:** free key, daily limits. Google may use free-tier requests to improve its products.

One request usually takes several AI calls. Free models can be slower and make more mistakes.

## Build from source

Requires macOS 13+ and Xcode command line tools (Swift 5.9+).

```bash
make run        # lite build, opens dist/Oppy.app
make test       # unit tests
make full       # bundles whisper.cpp + model (brew install cmake)
```

`make run` signs with your Apple Development certificate if you have one, so macOS permissions survive rebuilds. Builds from `make app` are ad-hoc signed and lose them. If a permission looks on but Oppy doesn't see it, use Settings → Permissions → **Reset and ask again**.

Options: `VERSION=1.0.0`, `WHISPER_MODEL=ggml-small.en-q5_1.bin`, `WHISPER_REF=v1.7.6`, `ARCH_FLAGS="--arch arm64 --arch x86_64"`.

## Release

Push a tag like `v0.2.0`. GitHub Actions builds the disk image and zips, publishes the release, and updates the Homebrew cask in `Casks/`.

## Contributing

See [AGENTS.md](AGENTS.md) and [CODE_CONVENTIONS.md](CODE_CONVENTIONS.md).

## License

MIT
