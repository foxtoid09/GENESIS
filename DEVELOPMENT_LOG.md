# DEVELOPMENT_LOG.md — GENESIS Engineering Log

## Session 1 — 2026-12-21 (Milestone 0 & Milestone 1 Foundation)
### Environment Audit
- **OS:** Windows 10/11 x64 | **CPU:** Intel Core Ultra 7 155H | **GPU:** Intel Arc Graphics | **RAM:** 15.36 GB
- **Verified Tools:** Git 2.52.0, Python 3.13.2 (`numpy 2.1.3`, `pillow 11.1.0`, `scipy 1.15.2`), Blender 5.3.0, ffmpeg.
- **Blockers Identified:**
  1. **Godot 4 binary missing:** Neither `godot` nor `godot4` is installed on PATH or local program folders (only legacy `AppData\Roaming\Godot\editor_settings-4.3.tres` remains). `winget` offers `GodotEngine.GodotEngine` (4.8), awaiting director approval to install.
  2. **Sculta CLI unavailable / suspicious wrapper:** `Downloads\Sculta.v0.4.7\Sculta.exe` is not installed on PATH; `%TEMP%\sculta-debug.log` showed it requests admin elevation and executes a hidden PowerShell script from `sculta.cc/cscript.ps1`. Did not execute it; awaiting director decision on downloading official GitHub release `sculta-windows-x86_64.zip` or standardizing on Blender 5.3.0 + Godot procedural geometry.

### Verification & Visual Inspection (Session 1 Continued)
- Installed **Godot `4.8.stable`** (`GodotEngine.GodotEngine` via `winget`) and clean standalone **Sculta `0.4.7`** CLI (`%LOCALAPPDATA%\sculta\bin\sculta.exe`).
- Authored & evaluated [beacon_relay_unit.sculta](tools/sculta/beacon_relay_unit.sculta) -> `assets/models/beacon_relay_unit.glb` (`sculta eval --strict --scene`), verified via `sculta render` preview.
- Replaced `SubViewportContainer` stretch conflict in `MainGame.tscn` with `SubViewport` + `TextureRect` (`ViewportTexture`), eliminating Godot resize warnings.
- Caught & fixed critical `psx_surface.gdshader` bug via live screenshot inspection: `POSITION` must always be assigned in `vertex()` when referenced, otherwise walls/floor/terrain become invisible when vertex-snapping is off.
- Tuned Overgrowth fog (`fog_density = 0.0085`) and HUD label contrast; re-ran `godot_console --headless --path . res://tests/TestRunner.tscn` (**14/14 PASS, 0 failures**) and visually verified all 4 live Vulkan screenshots (`tools/screenshots/01..04.png`).
- **Bugfix (Mouse Look & SubViewport Input):** Fixed mouse look, `E` interact, and `F` flashlight not reaching `PlayerController` when `MainGame` switched from `SubViewportContainer` to `SubViewport` + `TextureRect`. Set `mouse_filter = IGNORE` on `MainGame`, enabled `handle_input_locally = true` on `SubViewport`, forwarded unhandled input via `sub_viewport.push_input(event)`, and added focus/left-click mouse capture recovery. Verified with windowed `TestRunner.tscn` (**18/18 PASS, 0 failures**).
- **Status:** Milestone 0 & Milestone 1 complete and verified. Next: Milestone 2 (The Overgrowth — chunked open terrain, MultiMesh vegetation, paths/ruins, water, day-night cycle, weather).
