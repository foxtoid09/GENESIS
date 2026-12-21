# ASSET_MANIFEST.md — GENESIS Original Assets

All assets are original and generated reproducibly from scripts in `tools/`.

## 3D Models (`assets/models/*.glb`)
Generated via `tools/sculta/*.sculta` (Sculta 0.4.7 CLI):
- `beacon_relay_unit.glb` — Machined dark-alloy field relay unit with beveled basalt plinth and glowing Genesis cyan core.

Generated via `tools/generate_models.py` (Blender 5.3.0 headless):
- `stasis_pod.glb` — Damaged cylindrical containment pod with open front frame & base plinth.
- `terminal_console.glb` — Angled industrial research terminal with screen recess.
- `airlock_door.glb` — Heavy ribbed bulkhead door panel + frame.
- `monolith_pillar.glb` — Weathered ancient Genesis monolith with recessed glowing conduit channels.
- `pine_tree.glb` — Stylized low-poly overgrown conifer with tiered faceted canopy.
- `boulder_cluster.glb` — Faceted mossy rock formation.
- `relay_pylon.glb` — Tall ruined communications/energy pylon landmark visible from afar.
- `crate_supply.glb` — Beveled industrial storage crate.

## Textures (`assets/textures/*.png`)
Generated via `tools/generate_textures.py` (Python 3.13 + NumPy + Pillow, nearest-neighbor retro pixel art):
- `concrete_wall.png`, `metal_floor.png`, `rusted_hull.png`, `moss_ground.png`, `bark_pine.png`, `foliage_pine.png`, `monolith_stone.png`, `emissive_cyan.png`, `emissive_amber.png`.

## Audio (`assets/audio/*.wav`)
Generated via `tools/generate_audio.py` (Python 3.13 + NumPy + SciPy):
- `step_metal.wav`, `step_earth.wav`, `door_airlock.wav`, `terminal_beep.wav`, `flashlight_click.wav`, `ambience_chamber.wav`, `ambience_wind.wav`.
