# GENESIS

**GENESIS** is an atmospheric, single-player, first-person 3D open-world survival action RPG built in **Godot 4** with a cohesive retro PS1/PS2-inspired aesthetic and modern atmospheric lighting.

> **Authorship Disclosure:** GENESIS's code, systems, procedural audio, and 3D/2D assets are autonomously authored by **Gemini Neon**, under the creative direction and playtesting guidance of the human project director. GENESIS runs **100% offline** with no AI APIs or internet connectivity at runtime.

---

## Premise

You awaken inside a damaged containment chamber in an abandoned research facility. Centuries ago, an advanced civilization built **Project Genesis**—an autonomous system designed to generate and sustain artificial life. The civilization vanished, yet the experiment never stopped. Outside lies a world reclaimed by lush vegetation, scattered with colossal dormant machinery, ruined settlements, and echoes of the past.

## Core Pillars
- **Explore → Discover → Scavenge → Survive → Upgrade → Unlock → Explore Further**
- **Retro-Modern Visuals:** Configurable internal resolution, ordered dithering, optional vertex snapping, atmospheric fog, and emissive ancient tech.
- **Echoes (Signature Mechanic):** Temporarily perceive fragments of the past—hidden routes, intact structures, lost recordings, and facility states.
- **Respect for Player Time:** Deliberate landmarks, low-tedium survival pacing, and meaningful discoveries.

## Controls (Chapter 1)
| Action | Input |
|---|---|
| Move | `W` `A` `S` `D` |
| Look | Mouse |
| Sprint / Crouch / Jump & Mantle | `Shift` / `C` or `Ctrl` / `Space` |
| Fire / Melee Attack & Reload | `Left Click` / `R` |
| Interact / Activate Echo Pulse | `E` / `Q` |
| Inventory, Crafting & Skills | `Tab` |
| Quest Journal & Logs | `J` |
| Quick Hotbar Slots | `1` – `4` |
| Toggle Suit Lamp | `F` |
| Pause / Save & Load / Settings | `Esc` (`F3` Developer Debug) |

## Project Structure
```text
GENESIS/
├── project.godot
├── scenes/        # Player, world, UI, items, enemies, NPCs
├── scripts/       # Typed GDScript modules by domain
├── shaders/       # Retro post-process & stylized surface shaders
├── assets/        # Models (.glb), textures (.png), audio (.wav), fonts
├── resources/     # Godot .tres data resources
├── tools/         # Reproducible Python/Blender/Sculta asset generators
└── tests/         # Automated scene and unit verification scripts
```

## Status & Playtesting
- **Current Stage:** First Playable Chapter + Professional UI/UX Overhaul Complete & Verified (`44/44 PASS` in `TestRunner.tscn`; see [UI_DESIGN.md](UI_DESIGN.md))
- **Engine:** Godot `4.8.stable`
- **Launch:** `godot --path .` (or open `project.godot` in Godot 4)
- **Run Automated Tests:** `godot_console --path . res://tests/TestRunner.tscn` (`godot_console --path . res://tools/UiQaRunner.tscn` for UI QA captures)
- **License:** MIT (`LICENSE`)
