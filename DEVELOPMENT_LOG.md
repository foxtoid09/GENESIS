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
- **Major Visual Quality Overhaul:**
  - Produced 21 detailed Sculta hard-surface/architectural/megastructure models (`corridor_module`, `observation_window`, `research_generator`, `storage_shelf`, `office_chair`, `metal_staircase`, `railing_section`, `bridge_collapsed`, `ancient_artifact`, `megastructure_spire`, `megastructure_inner_ring`, etc.).
  - Produced 6 distinct organic tree species with roots, branches, and alpha-cutout foliage sprays (`tree_spruce_mature`, `tree_pine_leaning`, `tree_pine_young`, `tree_oak_ancient`, `tree_birch_split`, `tree_dead_snag`) plus ferns, shrubs, mushrooms, exposed roots, fallen logs, and mossy rocks in Blender 5.3.0.
  - Authored 35 albedo + Sobel normal + alpha-cutout botanical textures and 4 new shaders (`terrain_blend.gdshader`, `water_stylized.gdshader`, `sky_retro.gdshader`, enhanced `psx_surface.gdshader` + `foliage_cutout.gdshader`).
  - Expanded Containment Chamber 04 with an observation window alcove, pressurized corridor (`z = -6..-14`), flickering emergency light, bunker overlook deck, and stairs down into the Overgrowth valley.
  - Added winding forest stream, collapsed bridge, observation campsite, rotating megastructure ring, drifting pollen particles, `AtmosphereController` (Golden/Day/Mist/Night presets), and expanded `SettingsMenu` presets (`Low`/`Medium`/`High`, shadow/fog/SSAO/bloom/vegetation density controls).
  - **Measured Performance:** `63.3 FPS` (`15.8 ms` avg frame time, `818` draw calls, `1,374` objects, `222,353` primitives) in the Overgrowth valley on Intel Arc Graphics; **18/18 PASS** in `TestRunner.tscn` and all 8 overhaul viewpoints + `00_main_menu` visually verified.
- **Advanced Technical Art & Rendering Pass:**
  - Built [VegetationScatter.gd](scripts/world/VegetationScatter.gd): batched all 6 tree species, ferns, shrubs, 2,100+ grass/wildflower tufts, and 180 distant ridge billboard impostors into `MultiMeshInstance3D` with per-instance color variation, world-space wind gust fields, and visibility-range LOD.
  - Upgraded `terrain_blend.gdshader` (triplanar cliffs, slope/height blending, macro variation, detail normal mapping, 2-tap parallax offset, procedural moss, drifting cloud shadows), `psx_surface.gdshader` (upward moss grounding, optional PS1 affine UV warp), and `water_stylized.gdshader` (`DEPTH_TEXTURE` depth fade & shoreline foam, `SCREEN_TEXTURE` refraction, layered flow-map normals).
  - Added native Godot 4 `ReflectionProbe`s (interior + valley), `OccluderInstance3D` bunker culling, localized `FogVolume` stream/clearing mist, native `Decal`s (`decal_oil_scorch`, `decal_moss_patch`), ACES tone mapping, 4-split CSM shadows, soft Fresnel `godray_soft.gdshader` shafts, and depth-faded `GPUParticles3D` (chamber steam, drifting leaves, golden pollen).
  - Added `PS1 Affine Warp` and `Indirect Light (SSIL)` toggles in `SettingsMenu` + `GameSettings`.
  - **Measured Performance (`1280×720` Windowed, Intel Arc Graphics):** Medium Preset `60.0 FPS` (`CPU 1.55 ms`, `GPU 10.85 ms`, `774` draw calls); High Preset with SSIL & Volumetric Fog `59.9 FPS` (`CPU 1.92 ms`, `GPU 13.70 ms`, `847` draw calls).
- **Status:** Milestone 0, Milestone 1, Visual Overhaul, and Technical Art Pass complete. Ready for **Milestone 2 — The Overgrowth**.
