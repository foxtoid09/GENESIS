# GENESIS

**GENESIS** is an atmospheric, single-player, first-person 3D open-world survival action RPG built in **Godot 4** with a cohesive retro PS1/PS2-inspired aesthetic and modern atmospheric lighting.

> **Authorship Disclosure:** GENESIS's code, systems, procedural audio, and 3D/2D assets are autonomously authored by **Gemini Neon**, under the creative direction and playtesting guidance of the human project director. GENESIS runs **100% offline** with no AI APIs or internet connectivity at runtime.

---

## Awakening

The forest has grown over the remains of a human settlement. You wake inside a crumbling stone shell at a cave mouth. Across the river, someone else is still trapped. Find shelter, follow the mineral drip back to its source and decide who will help you found Haven.

The title screen overlooks the live valley. **New Awakening** starts the opening scene. **Continue** resumes the newest save, including autosaves. **Load Game** lets you choose a slot. Open Settings from the title or pause screen to change sound, look sensitivity, invert Y, fullscreen, VSync and field of view.

## Controls

| Action | Input |
|---|---|
| Walk and look | WASD and mouse |
| Sprint or jump after reaching grass | Shift or Space |
| Gather or inspect | E or left click |
| Eat berries | B |
| Recall the current thought | H |
| Experiment with gathered materials | C or Tab |
| Add one unit or take one back | Click a pack item or a bench slot |
| Make a known design again | Click its name |
| Equip hatchet and chop | 1 then left click |
| Confirm or cancel placement | Left or right click |
| Apply a poultice or talk at camp | E |
| Inspect without spending a dose | Right click |
| Quick save or load | F5 or F9 |
| Pause, settings and saves | Esc |
| Skip the opening | Space or Esc during the cutscene |

## Project Structure
```text
GENESIS/
├── project.godot
├── awakening/     # Playable valley, first steps, survival, revival and Haven
├── scenes/        # Player, world, UI, items, enemies, NPCs
├── scripts/       # Typed GDScript modules by domain
├── shaders/       # Retro post-process & stylized surface shaders
├── assets/        # Models (.glb), textures (.png), audio (.wav), fonts
├── resources/     # Godot .tres data resources
├── tools/         # Reproducible Python/Blender/Sculta asset generators
└── tests/         # Automated scene and unit verification scripts
```

## Status & Playtesting
- The playable game covers Awakening through Founding Haven. See [UI_DESIGN.md](UI_DESIGN.md) for the current interface and archived chapter reference.
- **Engine:** Godot `4.8.stable`
- **Launch:** `godot --path .` (or open `project.godot` in Godot 4)
- Run the menu and save flow with `godot_console --headless --path . tests/ReleaseRunner.tscn -- --no-focus --save-profile=qa`. See [ARCHITECTURE.md](ARCHITECTURE.md) for the other runners and budget checks.
- **License:** MIT (`LICENSE`)
