# ASSET_MANIFEST.md — GENESIS Original Assets

All assets are original and generated reproducibly from scripts in `tools/`.

## Sculta + Blender Hybrid Character & Weapon Benchmark (Batch A/B)
All benchmark assets combine pure-Rust **Sculta `0.4.7`** hard-surface CAD (`tools/sculta/*.sculta`) with **Blender `5.3.0`** anatomical modeling, UV atlasing, skeletal skinning, and NLA animation baking (`tools/generate_benchmark_models.py`), paired with **Pillow/NumPy** `1024×1024` PBR texture sets (`tools/generate_benchmark_textures.py` -> `assets/textures/benchmark/`):
- **Genesis Service Pistol (`weapon_service_pistol.glb`):** `1,310` tris, `5` bones (`pistol_root`, `slide`, `trigger`, `hammer`, `magazine`), `3` animations (`idle`, `fire`, `reload`), `1024×1024` Albedo/Normal/ORM/Emissive maps (`pistol_*.png`).
- **First-Person Arms (`fp_rig_arms.glb`):** `2,156` tris (with attached pistol), `34` bones (individual 3-joint fingers + `WeaponSocket.R`), `7` animations (`pistol_idle`, `pistol_walk`, `pistol_sprint`, `pistol_fire`, `pistol_reload`, `pistol_equip`, `pistol_inspect`), `1024×1024` Albedo/Normal/ORM/Emissive maps (`fp_arms_*.png`).
- **Haven NPC — Lyra (`npc_lyra.glb`):** `3,134` tris, `18` bones humanoid rig + Sculta forehead goggles/chest scanner/belt buckle (`lyra_props.sculta`), `4` animations (`idle_breathing`, `idle_look`, `walk`, `talk_gesture`), `1024×1024` Albedo/Normal/ORM/Emissive maps (`lyra_*.png`).
- **License:** 100% original procedural & authored project assets (MIT/CC0-compatible, offline zero-API).

## Sculta 3D Models (`tools/sculta/*.sculta` -> `assets/models/*.glb`)
Built via `tools/build_sculta_assets.py` (Sculta 0.4.7 CLI):
- **Sci-Fi & Megastructure:** `stasis_pod.glb`, `terminal_console.glb`, `monolith_pillar.glb`, `beacon_relay_unit.glb`, `ancient_artifact.glb`, `relay_pylon.glb`, `megastructure_spire.glb`, `megastructure_inner_ring.glb`.
- **Equipment, Weapons & Characters:** `fp_rig_arms.glb`, `weapon_service_pistol.glb`, `weapon_shock_baton.glb`, `weapon_scattergun.glb`, `enemy_strider.glb`, `enemy_sentinel.glb`, `enemy_hollow.glb`, `npc_settler.glb`.
- **Architectural & Industrial:** `airlock_door.glb`, `corridor_module.glb`, `facility_rib.glb`, `observation_window.glb`, `pipe_assembly.glb`, `metal_staircase.glb`, `railing_section.glb`, `research_generator.glb`, `storage_shelf.glb`, `office_chair.glb`, `crate_supply.glb`, `ruined_arch.glb`, `bridge_collapsed.glb`.
- **Geological Formations:** `cliff_ledge.glb`, `boulder_cluster_crag.glb`.

## Blender Natural Models (`tools/generate_models.py` -> `assets/models/*.glb`)
Built via Blender 5.3.0 headless Python:
- **6 Distinct Tree Species/Ages:** `tree_spruce_mature.glb`, `tree_pine_leaning.glb`, `tree_pine_young.glb`, `tree_oak_ancient.glb`, `tree_birch_split.glb`, `tree_dead_snag.glb`.
- **Undergrowth & Debris:** `fern_clump.glb`, `shrub_bush.glb`, `fallen_log.glb`, `exposed_roots.glb`, `mushroom_cluster.glb`.
- **Rocks & Cliffs:** `boulder_moss_a.glb`, `boulder_moss_b.glb`, `cliff_outcrop.glb`.

## Textures (`tools/generate_textures.py` -> `assets/textures/*.png`)
- **Architectural/Metal (Albedo + Normal):** `concrete_wall(_n).png`, `concrete_damaged(_n).png`, `painted_metal(_n).png`, `rusted_hull(_n).png`, `metal_floor(_n).png`, `hazard_stripe.png`, `warning_sign.png`.
- **Terrain & Bark (Albedo + Normal):** `moss_ground(_n).png`, `forest_soil(_n).png`, `gravel_mud(_n).png`, `cliff_rock(_n).png`, `stone_path(_n).png`, `bark_pine(_n).png`, `bark_hardwood(_n).png`, `monolith_stone(_n).png`.
- **Alpha-Cutout Botanical Sprites:** `bough_pine.png`, `bough_broadleaf.png`, `fern_frond.png`, `grass_tuft.png`, `grass_wildflower.png`.
- **Emissives:** `emissive_cyan.png`, `emissive_amber.png`.

## Audio (`tools/generate_audio.py` -> `assets/audio/*.wav`)
- **Exploration & UI:** `step_metal.wav`, `step_earth.wav`, `door_airlock.wav`, `terminal_beep.wav`, `flashlight_click.wav`, `pickup_item.wav`, `echo_pulse.wav`, `quest_complete.wav`, `ambience_chamber.wav`, `ambience_wind.wav`, `ui_hover.wav`, `ui_select.wav`, `ui_back.wav`, `menu_ambience.wav`.
- **Combat & AI:** `pistol_fire.wav`, `scattergun_fire.wav`, `baton_swing.wav`, `baton_hit.wav`, `reload_click.wav`, `empty_click.wav`, `enemy_hit.wav`, `enemy_alert.wav`, `player_hurt.wav`.

## Typography & Fallback Imagery (`assets/fonts/`, `assets/textures/`)
- **Fonts (SIL Open Font License 1.1):** `Barlow-Bold.ttf`, `Barlow-Medium.ttf`, `BarlowCondensed-Bold.ttf`, `BarlowCondensed-SemiBold.ttf`, `IBMPlexSans.ttf`, `IBMPlexMono-Regular.ttf`.
- **Menu Fallback:** `menu_fallback.png` (captured Overgrowth & Halo vista for low-end static backdrop toggle).
