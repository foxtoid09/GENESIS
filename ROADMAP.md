# GENESIS scientific survival roadmap

## Before Milestone 6

- [x] Match the menu lettering to the opening stone inscription, space out observations and replace the recipe list with a three-slot experiment bench and saved designs.

## Release polish

- [x] Use a live valley title screen and share settings and save slots with pause.
- [x] Add short original music and foley, conversation framing and fading equipment feedback.
- [x] Dress the banks with batched flora, decaying timber, two reclaimed landmarks and night lights.
- [x] Give both companions camp poses, nearby eye contact and a brief check-in.
- [x] Exercise menu navigation and saved settings with an isolated release runner.

## Opening polish

- [x] Teach controls through a single contextual line and remember completed instructions across saves.
- [x] Tune walking, braking, landing, low steps, pickup focus, gathering audio and hatchet impact.
- [x] Give the player a full day to explore before Night Chill and slow survival decay and voice reminders.

## Milestone 5 — The First Revival

- [x] Night Chill, warmth from fire and shelter, and recurring dusk after rest.
- [x] Carved vessel, cave brine, one ancient resin cluster and a single fire-heated poultice.
- [x] Mira and Kael, a continuous in-engine revival, branching dialogue, the walk to camp and the founding autosave.
- [x] Double forage yields or improved chopping and functional timber storage. Persist the companion, remaining statue, camp and benefits.

## Before Milestone 5

- [x] Replace journal pages with timed, subtitled voice guidance and H reminders. Add light and butterflies at the bend and directional drip audio in the cave.
- [x] Blend cascade edges into the river, smooth swimming transitions, guard pause cursor ownership and align deer movement to their heading and terrain.

## Nature pivot — Milestone 4

- [x] Replace silent internal thoughts with pre-rendered offline spoken first-person narration (`VoiceNarrator.gd`) with ambient ducking and subtitles.
- [x] Add lightweight river physics (shallow wading drag/ripples, deep-water buoyancy swimming, underwater tint + audio low-pass muffling, and river drinking).
- [x] Add craftable `Lean-To Shelter` (`4 Wood Logs + 2 Vines + 2 Dry Sticks`), rest-until-morning fade transition, and morning narration.
- [x] Add auto-fading minimal Hunger and Thirst bars (< 70% visibility) and wild-berry hunger restoration.
- [x] Add parchment Pause Menu (`Esc`) and isolated JSON save/load system (`GenesisSave.gd` with 3 manual slots + autosave, `F5`/`F9`, and strict `user://saves/player/` vs `user://saves/qa_test/` separation).

## Nature pivot — Milestone 3

- [x] Add the cave mineral drip clue on cracked carapace remnants and explain the mineral reaction.
- [x] Unlock a parchment Primitive Crafting menu (`C` / `Tab`) backed by `CraftingDatabase` & `ItemDatabase` for Stone Hatchet and Campfire.
- [x] Equip the bare-hand Stone Hatchet (`1` or auto-equip), chop valley saplings to fell them into `Wood Log` pickups, and place/spark Campfires with flickering light, embers, smoke, and warmth recovery.
- [x] Separate the daylight cycle from tool crafting and delay night until 17½ minutes of active play.
- [x] Profile and optimize Awakening valley rendering (cutscene resource cleanup, MultiMesh batching, shadow/light culling, water/mist optimization, and deer proximity throttling).

## Nature pivot — Milestone 2

- [x] Hand off to slow walking with surface-specific steps and no permanent HUD.
- [x] Gate sprint, jump and the two vital strips by exploration and actual use.
- [x] Reuse the inventory and interaction ray for four materials and reactive deer.
- [x] Guide the player back to the cave after inspecting the stone figure.

Playtime depends on exploration. The earlier chapter roadmap remains on hold.

## Nature pivot — Milestone 1

The current milestone covers only the in-engine Awakening and continuous handoff to free movement. Legacy survival systems remain available for later integration. Earlier roadmap below is on hold.


- [x] S0. Audit and transition. See WORLD_PLAN.md and GAME_DESIGN.md.
- [x] S1. Five-region geography, bounded streaming, continuity, precision, memory and traversal tests.
- [ ] S2. Prove the first Overgrowth chain from gathering to a productive Haven. Target one square kilometre, 15-20 connected inventions and 45-90 minutes of meaningful play. Validate duration and density with playtests before expanding.
  - [x] First functional path with 17 records, four buildable work sites, timed processing, Echo evidence and Nara's water house.
  - [ ] Verify unaided pacing, expand the density of interesting sites beyond the chapter corridor, check inventory pressure, tune hints and profile long journeys.
- [ ] S3. Prove metallurgy, glass, workshops and specialist production.
- [ ] S4. Rustlands and chemistry. Introduce laboratories, pigments, medicine and fertilizers through safe simulation.
- [ ] S5. Drowned City, generation, distribution, radio and refrigeration.
- [ ] S6. Silent Peaks, engines, rail logistics and industrial automation.
- [ ] S7. Origin, computing, robotics, biotechnology and civilization decisions.
- [ ] S8. Populate tested travel corridors, optimize, complete story and accessibility, play through and package.

Each batch needs a local checkpoint, runtime tests, save round trip, screenshots and a performance check. Do not advance an age on the strength of a menu alone.

## Preserved chapter baseline

- [x] **Milestone 0 — Environment and Planning**
  - [x] Inspect hardware, Python, Git, Blender 5.3.0, ffmpeg.
  - [x] Verify Godot 4.8.stable & Sculta 0.4.7 CLI (`sculta.exe`).
  - [x] Initialize Git repository, directory layout, and core docs.
- [x] **Milestone 1 — Playable Foundation**
  - [x] Typed GDScript FPS controller (walk, sprint, crouch, jump, flashlight, interaction ray).
  - [x] Retro rendering pipeline (SubViewport resolution scaling + Bayer dither shader + PSX surface shader).
  - [x] Main Menu, Pause Menu, Settings Menu (FOV, sensitivity, volume, render scale, dither, vertex snap).
  - [x] Containment Chamber 04 + Airlock Door + Data Terminal + Overgrowth Threshold test world.
  - [x] Reproducible Sculta 0.4.7 & Blender 5.3.0 `.glb` models, Pillow pixelated textures, and synthesized `.wav` audio.
  - [x] Automated headless test run (`18/18 PASS` windowed) + live Vulkan launch & screenshot inspection.
- [x] **Visual Quality Overhaul (Art Production Milestone)**
  - [x] 21 Sculta architectural/sci-fi/megastructure models + 6 organic tree species & flora library.
  - [x] Albedo + normal map PBR retro textures + world-space terrain splat shader + stylized water & sky shaders.
  - [x] Observation alcove + pressurized corridor + bunker overlook + forest stream + collapsed bridge + campsite + megastructure.
- [x] **Advanced Technical Art & Rendering Pass**
  - [x] `VegetationScatter` MultiMesh instancing, world-space wind fields, per-instance colors, LOD & ridge impostors.
  - [x] Triplanar/splat/detail-normal/parallax terrain shader + depth-refractive stream water shader + decals.
  - [x] ACES tone mapping, 4-split CSM, `ReflectionProbe`s, `OccluderInstance3D`, `FogVolume` mist, SSIL & depth-faded VFX.
  - [x] Profiled Medium (`60.0 FPS`, `10.85 ms` GPU) & High (`59.9 FPS`, `13.70 ms` GPU) + visual screenshot iteration.
- [x] **Rendering Audit, Visual Bug Fixes & Refinement**
  - [x] Audited rendering pipeline & documented `VB-01`..`VB-08` in [VISUAL_BUG_REGISTER.md](VISUAL_BUG_REGISTER.md).
  - [x] Fixed P0 water depth/UV/normal/reflection defects (`depth_draw_never`, sinusoidal normals, stream clearance).
  - [x] Upgraded flanking mountains (domain-warped ridged terraces + `cliff_ledge.glb`), angular trail crags, Halo layering, interior readability, `retro_enabled` / `water_quality` settings, and `F3` `DebugOverlay`.
  - [x] Verified **20/20 PASS** in `TestRunner.tscn` + before/after/moving-camera screenshots (`60.0 FPS` Medium & High).
- [x] **Core Gameplay Systems & First Playable Chapter (Batches A–F)**
  - [x] Responsive FPS movement (mantle, fall damage, surface footsteps, rebindable controls) + Survival Stats + Atomic Inventory & Hotbar.
  - [x] Sculta FP arms, 3 weapons (Shock Baton, Service Pistol, Industrial Scattergun), 3 enemies (Strider, Sentinel Drone, Hollow), FSM AI & terrain NavigationRegion3D.
  - [x] Loot containers, field/workbench crafting, campfire recovery, 4-branch RPG progression, Death/Respawn.
  - [x] Haven Settlement (`Elias`, `Lyra`, `Silas`, `Nara`), branching dialogue, trading, `QuestManager` + `[J]` Journal.
  - [x] Signature Echo reconstruction mechanic (`EchoNode` + `echo_ghost.gdshader`) + Complete Chapter 1 Sequences A–F + atomic `SaveSystem`.
  - [x] Verified **40/40 PASS** in `TestRunner.tscn` + `00..16` screenshots (`61.5 FPS` Medium / `60.7 FPS` High).
- [x] **Professional UI/UX Overhaul & Reference-Accurate Main Menu**
  - [x] Industrial Obsidian/Charcoal/Bone/Teal design system (`GenesisTheme.gd`), `NavMenuItem.gd`, sharp 0px styling, SIL OFL Barlow / IBM Plex Sans / IBM Plex Mono fonts, and native `1920×1080` `canvas_items`/`expand` UI scaling.
  - [x] Reference-accurate Main Menu (`G E N E S I S`, smooth horizontal vignette shader, dedicated `MainMenuBackdrop` 3D Overgrowth + Halo vista, `menu_ambience.wav` + tactile UI SFX, static low-end fallback).
  - [x] Complete 7-category `SettingsMenu` (with Apply/Revert/Reset/10s display rollback + 6 AudioBuses), `SaveLoadPanel` (`autosave` + `slot_0..2`), `PauseMenu`, `ConfirmDialog`, minimal contextual `HudController`, 3D Sculta `ItemIconGenerator` + stack-splitting `InventoryPanel`, lower-third `DialogueUI`, `QuestJournalPanel`, and `IBMPlexMono` Terminal Reader.
  - [x] Verified **44/44 PASS** in `TestRunner.tscn` + multi-res `720p/1080p/1440p` & full-screen UI QA captures (`UiQaRunner.tscn`).
