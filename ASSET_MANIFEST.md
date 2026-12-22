# ASSET_MANIFEST.md — GENESIS Original Assets

Generated assets have source scripts in `tools/`. External assets and licenses are documented below.

## Awakening inscription and observations

- Cinzel variable font from [Google Fonts](https://github.com/google/fonts/tree/main/ofl/cinzel), SIL Open Font License 1.1. The font and Cinzel-OFL.txt are in assets/fonts.
- tools/title_swell.py creates the ten-second 24 kHz original bowed tone and shimmer in awakening/score/title.ogg. The lettering shader samples the existing mineral texture. TitleCard generates seeded dust.
- `python tools/generate_voice.py --sapi --reflections-only` supplies the horizon, trapped, dissolved and exposed scripts. These four WAVs use its Windows System.Speech fallback and FFmpeg. Mira and Kael retain their existing recordings.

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

## Haven and faction cast

[Studio lineup](tools/screenshots/cast/lineup.png) · [Generator](tools/generate_cast.py) · [Godot captures](tools/screenshots/cast)

The source characters are [Revline pedestrians](https://github.com/afraprg/revline/tree/bb0160de9f7f69a4701146080eb53e7d7553c44c/client/assets/characters), assembled from MakeHuman team MPFB 2 and MakeHuman system assets. Revline [identifies the pedestrian assets as CC0 1.0](https://github.com/afraprg/revline/blob/bb0160de9f7f69a4701146080eb53e7d7553c44c/docs/ASSETS.md). See also the [MakeHuman bundled asset license](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md#c-the-license-for-the-bundled-assets). Only the six GLB and WebP pairs listed in [the SHA-256 manifest](tools/cast_sources.json) are inputs. No third-party game code or animation files are shipped.

| File in assets/models | Revline source | Height | Triangles | Use |
|---|---|---:|---:|---|
| npc_elias.glb | m-old-caucasian | 1.775 m | 4,237 | Haven leader |
| npc_lyra.glb | f-young-caucasian | 1.695 m | 4,404 | Archivist explorer |
| npc_silas.glb | m-middle-asian | 1.735 m | 4,234 | Mechanic and trader |
| npc_nara.glb | f-middle-african | 1.685 m | 4,353 | Healer and biologist |
| npc_scavenger.glb | m-young-caucasian | 1.770 m | 4,490 | Reclaimer, inspector only |
| npc_archivist.glb | m-middle-african | 1.750 m | 4,258 | Scholar and Echo silhouette |

The build reduces the original high-detail meshes with separate triangle budgets for the eyes, brows, skin, hair, clothes and shoes. It fits the 53-joint skins to a neutral stance, recolors garment UV islands, adds field equipment and bakes four original looping clips. The GLBs include 512x512 character and 256x256 equipment textures, matte materials and a small emissive scanner display on Lyra. Godot extracts the field and gear PNGs on import. The legacy Blender benchmark generator no longer writes to the live Lyra path.

Feet rest at Y=0 and the characters face +Z. The controller loops idle_breathing, idle_look, walk and talk_gesture. The walk is sampled at 60 Hz for 1.45 m/s and a 0.8-second cycle. Regenerate it if changing patrol speed.

The game runs offline with the checked-in assets. Rebuilding requires Python 3.13, Pillow 11.1.0, NumPy 2.1.3, SciPy 1.15.2 and Node 24. The first build fetches the pinned sources into the build cache. Subsequent builds reuse verified files.

```powershell
$env:GENESIS_CAST_CACHE = Join-Path $env:TEMP 'genesis_internet'
npm install --prefix $env:GENESIS_CAST_CACHE meshoptimizer@0.25.0 --ignore-scripts --no-audit --no-fund
python tools/generate_cast.py
godot_console.exe --headless --editor --quit --path .
godot_console.exe --headless --path . --script tests/check_cast.gd
godot_console.exe --windowed --resolution 1280x720 --path . tests/TestRunner.tscn
godot_console.exe --windowed --resolution 1280x720 --path . tools/CastQaRunner.tscn
```

## Age I / field equipment

FieldModels.gd builds the timber shelter, clay vessels, hearth, kiln, raised bed and Haven water house deterministically at runtime. Shared local textures are bark_hardwood.png, cliff_rock.png and forest_soil.png. Gathering and crop stages reuse the existing project models referenced by ItemDatabase.gd and FieldLab.gd. No external services or new paid assets. Regenerate the rendered views under tools/screenshots/science with tests/ScienceRunner.tscn and the atlas and traversal views with tests/AtlasRunner.tscn.

## Awakening

Run python tools/awakening_sound.py with NumPy and SciPy to recreate six original synthetic WAV layers and cues. Valley.gd uses project foliage, textures, seeded meshes, multi-instance grass, shader water, spray and animated animal forms. Hands.gd builds the bare articulated hands. Shell.gd draws the fracture overlay. The menu image awakening/valley.png is a capture from the 58.4 second QA frame. The opening itself renders live.

On Windows with the Godot 4.8 stable release template installed, create the builds directory and run godot_console --headless --path . --export-release "Windows Desktop" builds/GENESIS.exe. The preset embeds the pack in one unsigned Windows x64 executable.

## Awakening visual pass

Run `python tools/awakening_assets.py` with requests and NumPy, then reimport the Godot project. Network access is only used during source acquisition. Generated GLBs and maps are checked in. The script verifies downloads against recorded digests or the Poly Haven manifest.

| Asset | Source | Changes |
|---|---|---|
| Forearm.glb | [Miodrag Sejic, Godot XR Tools](https://github.com/GodotVR/godot-xr-tools/tree/6fc5361db295c12b5e51ee5b9fee09751a4458e7/addons/godot-xr-tools/hands), CC0 | Extended the wrist vertices, mirrored the right hand at runtime, posed the finger bones and applied a rough skin material. |
| Stag.glb | [Quaternius, Deer](https://poly.pizza/m/T6Cs7tmMHJ), CC0 | Selected idle and feeding clips and changed the coat and roughness. |
| Schist.glb | [Poly Haven, Rock Moss Set 01](https://polyhaven.com/a/rock_moss_set_01), CC0 | Packed the six scanned meshes with 1K maps for the cave, banks and debris. |
| Rock face diffuse and normal maps | [Poly Haven, Rock Face](https://polyhaven.com/a/rock_face), CC0 | Tiled on the mask and cliff faces. |
| Carapace.glb | Original, generated by tools/awakening_assets.py | Ten individually pivoted sections with shared jagged boundaries and side walls. |

The trees, ferns, shrubs and ground cover use the project's existing assets. Valley.gd controls their placement and scale. The QA release runner writes PNGs into the Godot user data directory. The menu uses a capture of the new scene.

## Natural fracture, water and stone crust

The current Carapace.glb comes from ten warped Voronoi cells on either side of a single fault. Its physical openings reveal the live valley. The first small slab is Shard05. No emissive backing or yellow outline is used. Forearm.glb now has a second UV set projected from bind-space coordinates to keep the mask stable during finger motion. The original CC0 sources and hashes remain the same.

The generator also requires Pillow for mineral.png. Its red channel holds multiscale noise, green holds distance to cell boundaries and blue holds a second noise field. Crust.gdshader uses the mask plus the rock maps. Falls.gdshader scrolls the independent noise channels. River.gdshader uses water_normal.png and detail_noise_n.png with opaque color and depth buffers. No additional external assets are required.

## First Steps & First Discovery

The trail uses the existing stone scans, branch materials, fern, exposed roots, oak and Nara rig. DiscoveryTrail.gd fixes the stone figure in a raised-arm pose. Petrified.gdshader uses the existing mineral, moss and cliff textures. Quaternius deer retain the source walk and gallop clips through tools/awakening_assets.py. The retreat uses an accelerated walk cycle.

Run tools/awakening_sound.py with NumPy and SciPy to regenerate the three footstep sounds and the quiet wind and string chord in remembrance.wav. The exhaustion breath reuses breath.wav. No external assets or services were added.

## Milestone 3 — Cave Clue, Primitive Tools & Optimization

Run `blender --background --python tools/generate_primitive_tools.py` to generate `assets/models/stone_hatchet.glb` and `assets/models/wood_log.glb` using `bark_hardwood.png`, `cliff_rock.png`, `forest_soil.png`, and `moss_ground.png`.

Run `python tools/awakening_sound.py` to regenerate `awakening/drip.wav`, `awakening/chop.wav`, `awakening/tree_fall.wav`, `awakening/spark.wav`, and `awakening/fire_loop.wav`.

## Milestone 4 — Lean-To Shelter, Voice Narration & Water/Night Audio

Run `blender --background --python tools/generate_primitive_tools.py` to regenerate `assets/models/lean_to_shelter.glb` alongside `stone_hatchet.glb` and `wood_log.glb`.

Run `python tools/generate_voice.py` to regenerate nineteen pre-rendered 24 kHz mono WAV lines in `awakening/voice/`. The four new files are `voice_nudge_bend.wav`, `voice_nudge_return.wav`, `voice_nudge_tools.wav` and `voice_nudge_dusk.wav`. They use the original Andrew Multilingual Neural voice at −10% rate and −2 Hz pitch. The generator uses edge-tts at build time with a Windows speech fallback. Playback is entirely offline. The cave reuses `drip.wav` on a spatial player.

Run `python tools/awakening_sound.py` to regenerate `awakening/swim_stroke.wav`, `awakening/submerge.wav`, `awakening/resurface.wav`, `awakening/water_drink.wav`, and `awakening/night_dawn.wav`.

## Haven and the first revival

Survivor.gd reuses the CC0-based npc_nara.glb and npc_silas.glb skins, equipment and animations documented above. Runtime bone poses and attachments distinguish Mira and Kael. Petrified.gdshader blends the mineral noise into the original garment textures. The crossing, resin and rack use the existing fallen log, oak, exposed root, bark and stone resources. No online assets are loaded at runtime.

Run `python tools/haven_sound.py` to reproduce pour, fracture, scree, chill and gasp WAV files. `tools/generate_voice.py` adds nine 24 kHz mono speech clips. Andrew voices cold, botany, timber, brine, resin, heat and choice. Ava voices Mira and Brian voices Kael. The game ships the generated clips.

## Gathering feedback

Run `python tools/gather_sound.py` with NumPy and SciPy to rebuild `awakening/gather.wav`. This original 260 ms mono 24 kHz pickup sound combines filtered noise and two short synthesized knocks. StepFeedback varies playback pitch slightly on successful collection.

## Valley presentation

Run `python tools/valley_score.py` with NumPy, SciPy and SoundFile to render eleven original Ogg Vorbis assets under awakening/score. Sun, stone, evening, return and home are 12-second stereo pieces at 24 kHz. Hover, press, open, close, grip and made are mono foley at the same rate. All synthesis and the short stereo delay use local calculations, without external samples.

Riverbank.gd builds seeded flower and hollow-log meshes and batches existing forest mushrooms, ferns and stones. The broken stairs use the existing rock material. The arch reuses assets/models/ruined_arch.glb. ValleyGround combines forest_soil and moss_ground. NightLights drives fireflies and stars. Canopy adapts the existing foliage cutout shader for the valley. The title and portrait shaders use the live scene. The interface uses the existing IBM Plex Sans font.
