# ARCHITECTURE.md — GENESIS Technical Architecture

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
