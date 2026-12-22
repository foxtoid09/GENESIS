# UI_DESIGN.md — GENESIS Interface & UX Specification

## Awakening interface

The live valley is the title screen. A slow camera drift leaves the waterfall on the right and ivory type on a shaded left edge. Warm gold marks keyboard focus and the selected option. The title and pause screens share the same forest-green settings sheet and parchment slot picker. The slot picker shows the current profile only. Continue appears only when a save is available.

The pause sheet, crafting panel and dialogue use ink and parchment. Esc backs out of a nested sheet first. The field HUD reserves the bottom centre for a single instruction or thought. A temporary bottom-right line distinguishes tools in hand from supplies in the pack. H shows a single thought without a recipe or shopping list. The three bench slots hold stacks. Each inventory click adds one unit and each slot click takes one back. A flame marks nearby heat. Known Designs shows only successful discoveries. The opening and menu share Cinzel lettering. The opening inscription rises above a fine rule as the stone catches light. Companion conversations use a soft peripheral blur behind the parchment.

## Archived chapter reference

## 1. Visual Identity & Design System
GENESIS uses an industrial retro-futuristic visual system (`scripts/ui/GenesisTheme.gd`) inspired by abandoned scientific infrastructure and experimental biotechnology. All UI renders at native display resolution (`1920 × 1080` reference stretched cleanly via `canvas_items` / `expand`), decoupled from the internal 3D SubViewport pixelation scale.

### Primary Color Palette
| Token | Hex | Usage |
|---|---|---|
| Obsidian | `#101713` | Primary backgrounds, modal surfaces, horizontal menu vignette |
| Industrial Charcoal | `#29352F` | Dividers, secondary button fills, hairline frames |
| Bone White | `#D6DED5` | Primary titles, body copy, readable labels |
| Muted Sage | `#8B9B92` | Subtitles, metadata, inactive navigation items |
| Genesis Teal | `#79C9B5` | Selection indicator bars, active focus, Genesis tech, terminals |
| Warning Amber | `#D6A35C` | Survival alerts, stamina/ration warnings, confirmation caution |
| Critical Red | `#B74E49` | Low health alerts, destructive actions (delete/quit) |

### Geometry & Components
- **Sharp Rectangular Corners:** `0px` border radius across panels, buttons, progress bars, and selection highlights.
- **NavMenuItem (`scripts/ui/NavMenuItem.gd`):** Borderless left-aligned text option; focused/hovered state activates a `6px` vertical `#79C9B5` bar on the left plus a `570px` horizontal translucent highlight fading to transparent on the right (`reduced_motion` skips tweens cleanly).
- **ConfirmDialog (`scenes/ui/ConfirmDialog.tscn`):** Reusable sharp obsidian modal supporting OK/Cancel callbacks and timed auto-rollback countdowns.

## 2. Typography (`assets/fonts/`, SIL Open Font License 1.1)
- **Display Wordmark & Headings:** `Barlow-Bold.ttf`, `BarlowCondensed-Bold.ttf`, `BarlowCondensed-SemiBold.ttf`.
- **Body, Dialogue & UI Copy:** `IBMPlexSans.ttf`, `Barlow-Medium.ttf`.
- **Scientific Terminals, Logs & Telemetry:** `IBMPlexMono-Regular.ttf`.

## 3. Main Menu & Reference Alignment
- **Reference Proportions (`1920 × 1080` base):** Left margin `105px`, `G E N E S I S` bold bone-white wordmark at `y ≈ 158–252`, `HUMANITY ENDED. LIFE DID NOT.` tracked uppercase tagline below, left-aligned stacked options (`CONTINUE`, `NEW GAME`, `LOAD GAME`, `SETTINGS`, `CREDITS`, `EXIT GAME`) at `81px` pitch, and muted technical footers (`DEVELOPMENT BUILD // v0.1` bottom-left, `PROJECT G-017` bottom-right).
- **Smooth Gradient Overlay (`shaders/menu_vignette.gdshader`):** Horizontal alpha gradient from near-opaque Obsidian on the left edge fading smoothly past center to transparent on the right—no hard vertical card seam.
- **Dedicated 3D Backdrop (`scripts/ui/MainMenuBackdrop.gd`):** Renders a lightweight, menu-specific Overgrowth clearing with layered pine silhouettes, mountain ridges, subtle drifting mist/wind, slow breathing camera drift, and **The Halo** framed in the rightmost third (`res://assets/textures/menu_fallback.png` provides the low-end static fallback toggled via Display settings).

## 4. Menus, HUD & Diegetic Screens
- **Settings (`scenes/ui/SettingsMenu.tscn`):** 7 functional left-tab categories (`DISPLAY`, `GRAPHICS`, `RETRO EFFECTS`, `AUDIO`, `CONTROLS`, `GAMEPLAY`, `ACCESSIBILITY`) with `APPLY`, `REVERT`, `RESET DEFAULTS`, `BACK`, `user://settings.cfg` persistence (`SETTINGS_VERSION = 3`), 6 independent AudioBuses (`Master`, `Music`, `SFX`, `Ambient`, `Dialogue`, `UI`), and a 10-second automatic rollback timer on display mode/resolution changes.
- **Multi-Slot Save/Load (`scenes/ui/SaveLoadPanel.tscn`):** `autosave` plus 3 manual slots (`slot_0`..`slot_2`) displaying real region, quest, playtime, and UTC timestamp metadata with overwrite/delete confirmations.
- **Minimal HUD (`scenes/ui/HudController.tscn`):** Corner-minimal vitals (`VIT`, contextual `STM`, hunger/hydration warnings), equipped weapon/ammo + contextual `SUIT ENG`, compact `4`-slot bottom quickbar, center interaction dot, top zone/objective strips, and automatic HUD strip hiding while any modal is open.
- **Inventory & 3D Studio Thumbnails (`scripts/ui/ItemIconGenerator.gd` + `InventoryPanel.gd`):** Pre-warms `128×128` offscreen 3D isometric renders of actual Sculta `.glb` and item geometry via AABB auto-centering, alongside Stack Splitting, Hotbar assignment, Crafting, and Suit Progression tabs.
- **Dialogue Strip, Journal & Terminals:** Lower-third `DialogueUI` preserving NPC & world visibility (with Barter trading and configurable subtitle size/opacity), `QuestJournalPanel`, and `IBMPlexMono` `LogPanel` terminal reader.

## 5. Multi-Resolution & Visual QA Summary
- Verified via `tools/UiQaRunner.tscn` across `1280×720`, `1920×1080`, and `2560×1440` (`tools/screenshots/ui_*.png`): left margins, wordmark scale, selection indicators, and right-third Halo framing scale proportionally without clipping or blur.
- **Known Limitations:** `ui_main_menu` `00_main_menu.png` in `ScreenshotRunner.tscn` captures early during the ~1s menu startup fade-in; `UiQaRunner.tscn` (`skip_intro_instant()`) validates the settled state. Controller analog remapping is not currently exposed because movement targets mouse + keyboard PC controls.
