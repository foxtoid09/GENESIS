# ASSET_MANIFEST.md — GENESIS Original Assets

All assets are original and generated reproducibly from scripts in `tools/`.

## 3D Models (`assets/models/*.glb`)
Generated via `tools/sculta/*.sculta` + `tools/build_sculta_assets.py` (Sculta 0.4.7 CLI):
- `stasis_pod.glb` — Octagonal damaged stasis pod with rear ribs, overhead gantry arm, and muted bio-core.
- `terminal_console.glb` — Research workstation with recessed CRT hood, angled desk, and side cable port.
- `airlock_door.glb` — Heavy ribbed containment blast bulkhead with lock wheel and hazard bar.
- `facility_rib.glb` — Concrete/steel structural wall column with gusset brace.
- `pipe_assembly.glb` — Curved industrial twin-pipe run (`bezier` + `tube`) with flanges and red valve wheel.
- `beacon_relay_unit.glb` — Machined dark-alloy field relay unit with beveled basalt plinth and glowing core.
- `ruined_arch.glb` — Weathered ancient Genesis portal arch with stone damage and alloy inlays.
- `monolith_pillar.glb` — Stepped brutalist Genesis obelisk with buttresses and recessed energy core.
- `relay_pylon.glb` — Tapered lattice transmission tower with crown ring and amber beacon.
- `megastructure_spire.glb` — Colossal distant Genesis atmospheric ring tower for horizon skylines.
- `crate_supply.glb` — Ruggedized supply container with side grips and reinforcement bands.

Generated via `tools/generate_models.py` (Blender 5.3.0 headless):
- `pine_tree_a.glb`, `pine_tree_b.glb`, `pine_tree_c.glb` — Irregular organic conifers with curved trunks, branches, and asymmetric foliage clusters.
- `dead_snag.glb` — Gnarled leafless dead tree with broken limbs.
- `fallen_log.glb` — Mossy fallen trunk.
- `fern_bush_a.glb`, `fern_bush_b.glb` — Low-poly undergrowth shrub clusters.
- `boulder_a.glb`, `boulder_b.glb`, `cliff_outcrop.glb` — Faceted mossy boulders and stratified cliff outcrops.

## Textures (`assets/textures/*.png`)
Generated via `tools/generate_textures.py` (Python 3.13 + NumPy + Pillow, nearest-neighbor retro pixel art):
- `concrete_wall.png`, `concrete_damaged.png`, `metal_floor.png`, `rusted_hull.png`, `hazard_stripe.png`, `warning_sign.png`, `moss_ground.png`, `stone_path.png`, `cliff_rock.png`, `bark_pine.png`, `foliage_pine.png`, `grass_tuft.png` (RGBA cutout), `monolith_stone.png`, `emissive_cyan.png`, `emissive_amber.png`.

## Audio (`assets/audio/*.wav`)
Generated via `tools/generate_audio.py` (Python 3.13 + NumPy + SciPy):
- `step_metal.wav`, `step_earth.wav`, `door_airlock.wav`, `terminal_beep.wav`, `flashlight_click.wav`, `ambience_chamber.wav`, `ambience_wind.wav`.
