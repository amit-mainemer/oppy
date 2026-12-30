# AGENTS.md

WallE is a native macOS menu-bar app: a floating pixel robot that listens (STT), then runs an LLM tool loop to control the Mac. Replies are one short line in a speech bubble; it never speaks.

## Layout (`Sources/WallE/`)
- `Shared/` constants (`K`) and shared types
- `Config/` settings (UserDefaults + Keychain), permissions
- `Input/` global hotkeys, mic recorder with silence auto-stop, WAV encoding
- `Speech/` transcription: local whisper.cpp server or OpenAI-compatible endpoint
- `Agent/` LLM client, prompt, tool schemas, tool runner, risk checks
- `Mac/` shell, keyboard, mouse, screenshots
- `UI/` controller (state machine), overlay panel, robot sprite, bubble, settings

## Commands
- `swift build` — compile
- `make app` — build `dist/WallE.app` (lite)
- `make full` — bundle whisper.cpp + model (needs `cmake`)
- `make run` — build and open

## Rules
Follow [CODE_CONVENTIONS.md](CODE_CONVENTIONS.md): 300-line cap per file, constants in `K`, shared types in `Types.swift`, short comments, Conventional Commits, no co-author trailers.

## Adding a tool
1. Add a case to `ToolName` and a schema in `Agent/ToolSchemas.swift`.
2. Handle it in `Agent/ToolRunner.swift`; call `ui?.status(...)` with a short label.
3. If it can destroy data, route it through `gate(...)` and extend `Agent/Risk.swift`.

## Don'ts
- No App Sandbox: the agent needs shell and Apple Events.
- No hardcoded keys or provider-specific APIs; everything is OpenAI-compatible.
- Keep agent replies to one line.
