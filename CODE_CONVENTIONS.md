# Code Conventions

## Files
- No file over **300 lines**. Split by responsibility before you hit the cap.
- One main type per file, named after the file.

## Shared code
- Magic numbers, keys, URLs and defaults live in `Shared/Constants.swift` (`K.*`).
- Cross-module types (`Mood`, `ToolResult`, `WallEError`, presets) live in `Shared/Types.swift`.
- Reuse these; don't redeclare literals or ad-hoc enums.

## Style
- Comments are short and only explain *why*. No long doc blocks.
- Prefer `enum` namespaces for stateless helpers, `@MainActor final class` for stateful UI/agent objects.
- Throw `WallEError("short message")`; messages are shown to users, keep them brief.

## Commits
Conventional Commits, short and explanatory:

```
feat: add scroll tool
fix: stop recorder when mic disconnects
refactor: split settings tabs
docs: document LiteLLM setup
chore: bump whisper.cpp
```

- Imperative mood, lowercase, no trailing period, ≤ 72 chars.
- No co-author trailers.
