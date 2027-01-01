# WallE

A tiny open-source AI agent that lives at the top center of your screen. Talk to it, and it opens apps, types, browses, runs commands and clicks around, then answers in one short line on screen.

- **Bring your own models.** Speech-to-text and LLM are any OpenAI-compatible endpoint: LiteLLM, Ollama, LM Studio, OpenAI, OpenRouter, speaches, Groq…
- **Fully local option.** The *full* build bundles whisper.cpp + a model, so speech never leaves your Mac.
- **Sees your screen.** Takes a screenshot only when a request needs it, so it can click what it sees.
- **Safe by default.** Risky actions (`rm`, `sudo`, `kill`, force-push, deleting via AppleScript…) ask first.
- **Hands-free.** Say "Wall-E" and keep talking. The name is detected on your Mac, never in the cloud.
- **Finds anything.** Searches your whole Mac through Spotlight.
- **Remembers.** Today's conversation and your lasting preferences survive restarts.
- **Quiet.** It never talks back: short replies in a speech bubble, plus small robot chirps you can turn off.

## Download

Grab a zip from [Releases](../../releases):

| Build | What's inside |
|---|---|
| `WallE-full.zip` | App + bundled whisper.cpp + `base.en` model. Works offline for speech. |
| `WallE-lite.zip` | App only. Use an STT endpoint, or `brew install whisper-cpp`. |

Unzip, move to `/Applications`, then right-click → **Open** the first time (ad-hoc signed).

## Use

| Action | How |
|---|---|
| Talk hands-free | "Wall-E, open my project in VS Code" |
| Keep talking | After a reply he keeps listening, no wake word needed. Say "Bye Wall-E" or press Stop to end. |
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

Stored in `~/Library/Application Support/WallE/memory`. View, edit or clear it in Settings → Memory.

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
| OpenRouter | `https://openrouter.ai/api/v1` |

## Build from source

Requires macOS 13+ and Xcode command line tools (Swift 5.9+).

```bash
make run        # lite build, opens dist/WallE.app
make test       # unit tests
make full       # bundles whisper.cpp + model (brew install cmake)
```

`make run` signs with your Apple Development certificate if you have one, so macOS permissions survive rebuilds. Builds from `make app` are ad-hoc signed and lose them. If a permission looks on but WallE doesn't see it, use Settings → Permissions → **Reset and ask again**.

Options: `VERSION=1.0.0`, `WHISPER_MODEL=ggml-small.en-q5_1.bin`, `WHISPER_REF=v1.7.6`, `ARCH_FLAGS="--arch arm64 --arch x86_64"`.

## Release

Push a tag `v*`; GitHub Actions builds both zips and attaches them to the release.

## Contributing

See [AGENTS.md](AGENTS.md) and [CODE_CONVENTIONS.md](CODE_CONVENTIONS.md).

## License

MIT
