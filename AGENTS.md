# AGENTS.md — Autonomous Development Protocol for GENESIS

## Project Identity
- **Title:** GENESIS (Single-player first-person 3D open-world survival RPG)
- **Engine:** Godot 4 (Typed GDScript, Forward+ / Compatibility-friendly shaders)
- **Runtime:** 100% offline, standalone, zero runtime AI APIs or network calls.
- **Authorship:** Autonomous implementation and asset generation by Gemini Neon, with human creative direction and playtesting.

## Session Checklist
1. Read `AGENTS.md`, `GAME_DESIGN.md`, `ARCHITECTURE.md`, `ART_DIRECTION.md`, `ROADMAP.md`, and the latest entries of `DEVELOPMENT_LOG.md`.
2. Check `git status` and `git log -n 5`.
3. Pick the highest-priority unfinished task from `ROADMAP.md`.
4. Define measurable acceptance criteria before editing.
5. Implement using composition, signals, typed GDScript, and Godot `Resource` definitions.
6. Generate/update assets via reproducible scripts in `tools/` and log them in `ASSET_MANIFEST.md`.
7. Run automated tests in `tests/` and launch the game to verify runtime & visuals.
8. Inspect screenshots for visual tasks; fix root causes rather than guessing.
9. Update `DEVELOPMENT_LOG.md` and docs to match reality, then commit locally.

## Engineering Rules
- Always use explicit types in GDScript (`var speed: float = 6.0`, `func interact(actor: Node) -> void:`).
- Prefer composition (`Node` components + signals) over deep inheritance.
- Keep `scripts/core/` minimal; avoid bloated global singletons.
- Never access scene-tree objects from worker threads.
- Never fabricate test results, FPS metrics, or screenshot observations.
- Keep all asset generators reproducible in `tools/`.
