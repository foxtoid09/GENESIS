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
- **Visual Quality & Environmental Design Pass:**
  - Upgraded 11 hard-surface/architectural models in Sculta (`stasis_pod`, `terminal_console`, `airlock_door`, `facility_rib`, `pipe_assembly`, `beacon_relay_unit`, `ruined_arch`, `monolith_pillar`, `relay_pylon`, `megastructure_spire`, `crate_supply`) with vertex-color AO gradients and machined bevels.
  - Replaced stacked-cone trees in Blender with 3 irregular curved-trunk/branched conifer variants (`pine_tree_a/b/c`), `dead_snag`, `fallen_log`, `fern_bush_a/b`, `boulder_a/b`, and `cliff_outcrop`.
  - Upgraded texture library (`concrete_damaged`, `hazard_stripe`, `warning_sign`, `stone_path`, `cliff_rock`, RGBA `grass_tuft`).
  - Redesigned Containment Chamber 04 with structural ribs, ceiling beams, ventilation duct, pipes, floor cables, damaged walls, warning plaques, and concrete bunker exterior facade.
  - Redesigned Overgrowth valley terrain with sunken stone trail, flanking cliffs, mountain skyline, distant megastructure silhouette, clustered forest groves, and 1,400-instance wind-swayed `MultiMesh` grass.
  - Refined `retro_post.gdshader` (reduced coarse dither noise, preserved contrast), enabled SSAO, reduced fog washout (`fog_density = 0.0048`), and replaced permanent controls HUD text with contextual fading hints.
  - Verified with before/after screenshot inspection (`tools/screenshots/before/` vs `tools/screenshots/01..05.png`) and windowed `TestRunner.tscn`.
- **Status:** Milestone 0 & Milestone 1 complete and visually polished. Next: Milestone 2 (The Overgrowth — chunked open terrain, water, day-night cycle, weather).
