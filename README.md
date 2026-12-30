# WallE

A tiny open-source AI agent that lives in the top-left corner of your Mac. Talk to it, and it opens apps, types, browses, runs commands and clicks around, then answers in one short line on screen.

- **Bring your own models.** Speech-to-text and LLM are any OpenAI-compatible endpoint: LiteLLM, Ollama, LM Studio, OpenAI, OpenRouter, speaches, Groq…
- **Fully local option.** The *full* build bundles whisper.cpp + a model, so speech never leaves your Mac.
- **Sees your screen.** Uses a multimodal LLM with screenshots, so it can click what it sees.
- **Safe by default.** Risky actions (`rm`, `sudo`, `kill`, force-push, deleting via AppleScript…) ask first.
- **Silent.** It never talks back. Short, concise replies in a speech bubble.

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
| Talk | `⌥ Space` or click the robot. Stops when you go quiet. |
| Type a command | `⇧⌥ Space` or right-click → Type a command |
| Cancel | `Esc`, or click the robot while it works |
| Move | Drag the robot |
| Settings | Menu-bar cloud icon → Settings |

Examples: *"open Safari and go to github"*, *"how much disk space do I have"*, *"write a haiku in Notes"*, *"mute the volume"*.

## Setup

1. **Permissions** (Settings → Permissions): Microphone, Accessibility (typing/clicking), Screen Recording (vision). Automation prompts appear per app.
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
make full       # bundles whisper.cpp + model (brew install cmake)
```

Options: `VERSION=1.0.0`, `WHISPER_MODEL=ggml-small.en-q5_1.bin`, `WHISPER_REF=v1.7.6`, `ARCH_FLAGS="--arch arm64 --arch x86_64"`.

## Release

Push a tag `v*`; GitHub Actions builds both zips and attaches them to the release.

## Contributing

See [AGENTS.md](AGENTS.md) and [CODE_CONVENTIONS.md](CODE_CONVENTIONS.md).

## License

MIT
