# ARCHITECTURE.md — GENESIS Technical Architecture

## Title, settings and presentation

MainMenu builds a single live Valley. Its camera and ambient loops belong to the menu scene and are released when GameState changes to Awakening. The selected GenesisSave slot is consumed once, after the trail has initialized. Continue considers both manual slots and autosave. GameSettings writes user://settings.cfg for players and user://qa_settings.cfg during QA. ValleySettings is shared by the main and pause menus. It applies audio, look and display preferences immediately. Sliders persist on drag completion or closing the sheet. The cutscene blends to the configured FOV before control returns.

MenuMotion owns cancellable panel fades and brief UI sounds. ValleyScore crossfades non-looping cues. The filtered AwakeningNature bus sends to Ambient, narrator and survivor speech use Dialogue, and a master limiter caps peaks. Riverbank places seeded batches using the existing terrain heights. NightLights animates two MultiMeshes on the GPU. The dialogue vignette samples the screen only during revival conversations. A separate camp interaction area leaves the revived statue target disabled.

Run tests/ReleaseRunner.tscn with -- --no-focus --save-profile=qa for input-driven menus, settings reload, pause, save and both load paths. It requires the QA argument and clears QA slots. Use separate temporary APPDATA roots when running tests concurrently. The no-focus flag suppresses pointer capture and OS window mode changes. The fixture checks capture intent and settings state without taking focus. For performance use --windowed --position -4000,-4000 --resolution 1280x720 before the scene path, disable concurrent GPU work, and pass -- --no-focus --save-profile=qa --polish --check-budget after the scene. Milestone 3 samples 180 frames. Milestone 5 checks 45 frames.

## First revival

DiscoveryTrail owns Haven, the two Survivor rigs, the fallen crossing and the single resin cluster. FirstSteps handles movement, warmth and the interaction ray. Haven directs an 18.5-second physics timeline and opens DialogueUI with the Haven tree. A separate parchment presentation bypasses the legacy trading and quest hooks. The final answer starts the walk and saves the route. Arrival saves the idle position. The chosen ID determines both the perk and which rig remains petrified.

GenesisSave version 7 keeps ingredient counts in InventoryComponent and persists discovered_recipes as recipe IDs. Saves without that field start with an empty list. ExperimentBench stages up to three distinct stacks without moving items. CraftingDatabase matches exact counts. FirstSteps rechecks inventory, specialist and heat requirements at commit. Placeable designs enter the list only on confirmed placement. It saves the ValleyClock time and FieldHud lesson state. Older saves recover an approximate time from the previous lighting value and skip controls already implied by progress. The Haven record contains the harvested flag, inspected figures, companion, camp, path, foraging time and racks. Missing records on older saves start with both figures and an intact cluster. Saving is blocked during the animation and conversation. The last pre-revival save can still be loaded after quitting.

Run tests/Milestone5Runner.tscn with --headless --max-fps 60 -- --save-profile=qa, or --windowed --position -4000,-4000 --resolution 1280x720 followed by the scene and -- --no-focus --save-profile=qa --check-budget. The off-screen check requires at least 100 FPS and at most 241 draw calls. It uses the existing 45-frame valley camera and records user://haven5/*.png. QA runners clear only their QA slots.

## Awakening entry path

GameState.start_new_game opens awakening/Awakening.tscn. OpeningCutsceneController owns the timeline, input gate and temporary low-pass bus. Valley builds the central cell and wildlife. TerrainStream accepts a CharacterBody3D and keeps the existing outer atlas. The original MainGame scene, save data and survival systems stay separate. Use F6 to replay, Space or Esc to skip and Esc in free movement to pause. The menu releases the pointer and handles Esc even while the tree is paused. The player checks menu visibility before capturing on focus. The --opening-qa user argument drives a single pass from the menu and records frames in user data. Use isolated APPDATA for tests.


## 1. Architectural Principles
- **Composition over Inheritance:** Player, interactables, and entities compose modular child nodes (`InteractionDetector`, `FootstepEmitter`, `RetroSettingsApplier`) rather than deep class hierarchies.
- **Signals & Explicit Interfaces:** Interactables expose a shared `Interactable` component/class or `interact(actor: Node3D)` contract and emit `interacted` signals.
- **Data-Driven Resources:** Settings (`GameSettings`), audio/item definitions, and future RPG tables use Godot `Resource` scripts (`.tres` / `.gd`).
- **Scene-Tree Thread Safety:** Future chunk streaming prepares array/mesh buffers off-thread, applying nodes strictly on the main thread via `call_deferred`.

## 2. Directory Layout & Responsibilities
- `scripts/core/`:
  - `GameSettings.gd` (Autoload `SettingsManager`): Holds persisted settings (mouse sensitivity, FOV, volume, render scale, dithering, fullscreen, vsync) with versioned JSON/ConfigFile persistence (`user://settings.cfg`).
  - `GameState.gd` (Autoload `GameState`): Minimal scene transition & pause state coordinator.
- `scripts/player/`:
  - `PlayerController.gd`: `CharacterBody3D` FPS movement (walk, sprint, crouch with ceiling-clearance check, coyote-friendly jump, head-bob, suit flashlight, mouse look).
  - `InteractionRay.gd`: `RayCast3D` detector emitting target focus/unfocus signals to the HUD.
- `scripts/world/`:
  - `Interactable.gd`: Reusable base class/node for world interactions (prompt text, cooldown, one-shot/toggle, `interacted(actor)` signal).
  - `SlidingBlastDoor.gd`: Animates heavy containment airlock doors on trigger.
  - `DataTerminal.gd`: Displays discoverable lore fragments via the HUD inspection modal/toast.
  - `RetroWorldEnvironment.gd`: Syncs SubViewport internal resolution and retro shader parameters with `SettingsManager`.
- `scripts/ui/`:
  - Shared industrial theme & widgets (`GenesisTheme.gd`, `NavMenuItem.gd`, `ConfirmDialog.gd`, `ItemIconGenerator.gd`), cinematic menu (`MainMenu.gd`, `MainMenuBackdrop.gd`), multi-slot save/load (`SaveLoadPanel.gd`), 7-category settings (`SettingsMenu.gd`), pause (`PauseMenu.gd`), and gameplay HUD/modals (`HudController.gd`, `InventoryPanel.gd`, `DialogueUI.gd`, `QuestJournalPanel.gd`, `DebugOverlay.gd`). See [UI_DESIGN.md](UI_DESIGN.md).
- `shaders/`:
  - `retro_post.gdshader`: 4x4 Bayer ordered dithering + configurable color bit-depth quantization + subtle vignette/chromatic edge.
  - `psx_lit.gdshader`: Crisp pixelated nearest-neighbor surface shader with optional PS1-style vertex grid snapping and emissive channel.

## 3. Scene Hierarchy (Milestone 1)
```text
Main (Scene Root / SubViewport Container)
├── SubViewport (configurable internal resolution, e.g. 640x360 or native)
│   └── TestFacilityWorld (Node3D)
│       ├── WorldEnvironment + DirectionalLight3D
│       ├── ContainmentChamber (Geometry + Bio-Pod + Emergency Lights + Terminal + Airlock Door)
│       ├── OvergrowthThreshold (Terrain + Ruins + Trees + Beacon + Landmarks)
│       └── Player (CharacterBody3D + Camera3D + Flashlight + InteractionRay)
├── RetroPostOverlay (CanvasLayer / ColorRect with retro_post.gdshader)
├── GameplayHUD (Crosshair, Interaction Prompt, Terminal Reader, Controls Hint)
└── PauseMenu / SettingsMenu (Overlay CanvasLayer)
```

## Scientific world extension

See [World plan](WORLD_PLAN.md). WorldAtlas owns the metre-to-cell conversion and deterministic relief. TerrainStream keeps the chapter cell resident plus up to 25 terrain cells. Two independent numeric jobs run through WorkerThreadPool. Main-thread installation is limited to one completed job per frame during travel. Loading a remote save prepares its destination synchronously. The camera's 220 m far plane fits inside the two-cell ring. AtlasRunner exercises walk input, sample agreement, cell retirement, remote restoration and static memory sampling.

## World streaming and field science

The authored Overgrowth cell remains resident. TerrainStream accepts WorldAtlas numeric jobs, commits at most one finished worker tile per frame and signals collision-ready cells. Destination preparation can also run synchronously. FieldLab tracks live targets separately from cell mutations. It drops pending spawn queues with retired cells and budgets about one millisecond per frame for additional deposits, checking after each spawn. All scene instantiation stays on the main thread. See [world plan](WORLD_PLAN.md) for expansion boundaries.

Discovery resources form the dependency graph. The Science tab reads requirements, pack state and workstation proximity from FieldLab. InventoryComponent.exchange tries the complete change in a separate pack before publishing it. Placement rechecks costs, corners, water, settlement reservations and overlap at confirmation. Jobs consume inputs on start, retain results until collection succeeds and use elapsed simulation time. The stone edge and axe persist as acquired capabilities. The axe changes wood yield and the edge permits seed gathering. Neither occupies a weapon slot.

Version 2 saves include the clock, discoveries, attempts, Nara consultation, stable building counter and modified cells. Each cell stores spent site timers and structure records with transforms, jobs and cooldowns. Version 1 loads with empty field state. Keep the seed and site order stable until a migration is provided. Respawning the whole generated landscape from serialized meshes is unnecessary.

Run tests/TestRunner.tscn, tests/AtlasRunner.tscn and tests/ScienceRunner.tscn separately in a windowed debug build with an isolated user data directory. Require explicit PASS output and inspect errors. The science fixture uses the real gameplay scene, supplies a fuse, moves between field sites, invokes interactions and advances time. It tests the production chain independently of travel time and combat.

## Awakening camera and test captures

OpeningCutsceneController sets body position from two independent eased strides during the shot. Reduced motion keeps the body at the cave entrance. Skip and normal completion both evaluate the same final pose before allowing input. The existing player camera stays active throughout. Wind and birds run on world time so movement continues after control unlocks.

Run the project with -- --opening-qa to exercise menu, reveal, movement, replay, skip and menu return. For a fast pose review, start awakening/Awakening.tscn with -- --opening-qa --sample in an editor build. This jumps between timestamps and does not verify audio or simulation over time. Use a full run to judge debris, spray and ambient motion.

## Milestone 2 runtime

Awakening keeps one CharacterBody3D and Camera3D. FirstSteps extends PlayerController, uses the inherited movement, fall damage, bob, footstep distance and interaction ray, and supplies its own input allowlist. At handoff the camera's rotation and height move into the head pivot without replacing the camera. Only the legacy chapter instantiates the weapon, suit light and mantle sensors.

FirstSteps unlocks mobility at the grass boundary (Z ≤ −9.8 or |X| ≥ 6), with a fallback after 7.5 seconds of walking. Walking starts at 1.65 m/s. Later walking and sprint speeds are 3.15 and 6.1 m/s. Jump costs 19 stamina. Draining the last four points locks exertion until 24 points return. Hunger and thirst strips fade in when low. Water state has separate entry and exit depths. Collision handles bank contact while a damped spring supports swimming.

StepFeedback uses a 15.5 cm sphere when the interaction ray misses. A separate line check rejects occluded targets. Only pickup visuals pulse. A three-direction collision probe checks headroom, clearance and slope for steps up to 32 cm. View offsets smooth the rise and add brief dips on landing, gathering and chopping. ToolRig holds the striking arm for 40 ms on wood contact.

ValleyClock advances during play, independently of crafting. Daylight lasts 900 seconds, dusk 150, night 270 and dawn 45. Rest starts a fresh day. Night Chill checks the night phase directly. Valley renders the dusk and morning values.

DiscoveryTrail manages natural pickups, slope-aligned deer and the two petrified figures. FirstSteps derives guidance from discovery, tool, dusk and shelter state. FieldHud uses one backed label for the pending lessons, focused actions and placement. Completion removes a lesson. Subtitles and H reminders suspend the label. VoiceNarrator keeps the most recent observation during its cooldown and persists spoken IDs through GenesisSave. Loaded games receive one silent reflection in place of the initial valley line. Existing saves can still load because unknown fields are ignored. The archived chapter retains its unbound quest action.

Run tests/Milestone3Runner.tscn and tests/Milestone4Runner.tscn with -- --no-focus --save-profile=qa --polish to redirect screenshots to user://polish. Append --check-fullscreen to the windowed Milestone 4 run to exercise both display modes with focus. Use a separate APPDATA directory or run fixtures serially because they clear the same QA slots.

Run tests/FirstStepsRunner.tscn in a windowed debug build in addition to the chapter and opening tests. The fixture times the walk to the grass, tests landing, a 24 cm step and a blocking wall, then moves to known camera positions for aim assist, fall and statue checks. It advances a separate clock across day boundaries. It briefly sets stamina low to exercise exhaustion. Check for FIRST STEPS PASS and inspect user data captures prefixed steps_.
