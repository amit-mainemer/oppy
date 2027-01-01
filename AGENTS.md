# AGENTS.md

Oppy is a native macOS menu-bar app: a floating pixel robot that listens (STT), then runs an LLM tool loop to control the Mac. Replies are one short line in a speech bubble; it never speaks, only chirps (`UI/RobotSounds.swift`).

## Layout (`Sources/Oppy/`)
- `Shared/` constants (`K`) and shared types
- `Config/` settings (UserDefaults + Keychain), permissions
- `Input/` global hotkeys, shared mic stream, "Hey Oppy" wake word (on-device only), recorder with silence auto-stop, WAV encoding
- `Speech/` transcription: local whisper.cpp server or OpenAI-compatible endpoint
- `Agent/` LLM client, prompt, tool schemas, tool runner, risk checks
- `Memory/` daily conversation, lasting facts, summarizing, secret filter
- `Mac/` shell, keyboard, mouse, screenshots, files, apps, browser
- `UI/` controller (state machine), overlay panel, robot sprite, bubble, settings, first-run setup

## Commands
- `swift build` — compile
- `make test` — unit tests; set `SNAPSHOT_DIR` to also write PNGs of the windows
- `make app` — build `dist/Oppy.app` (lite)
- `make full` — bundle whisper.cpp + model (needs `cmake`)
- `make dmg` — `make full`, packed as `dist/Oppy.dmg`
- `make run` — build and open
- `make site` — serve the website (`docs/`, plain HTML/CSS/JS, no build step) at localhost:8123

## Rules
Follow [CODE_CONVENTIONS.md](CODE_CONVENTIONS.md): 300-line cap per file, constants in `K`, shared types in `Types.swift`, short comments, Conventional Commits, no co-author trailers.

## Adding a tool
1. Add a case to `ToolName` and a schema in `Agent/ToolSchemas.swift`.
2. Handle it in `Agent/ToolRunner.swift` or `ToolRunner+Workspace.swift`; call `ui?.status(...)` with a short label.
3. If it can destroy data, route it through `gate(...)` and extend `Agent/Risk.swift`.

## Don'ts
- No App Sandbox: the agent needs shell and Apple Events.
- No hardcoded keys or provider-specific APIs; everything is OpenAI-compatible.
- Never send wake-word audio off the Mac; `requiresOnDeviceRecognition` stays on.
- Keep agent replies to one line.
