# ART_DIRECTION.md — GENESIS Visual & Audio Identity

## 1. Visual Pillar: "Overgrown Relic Retro"
A deliberate fusion of late-PS1 / early-PS2 tactile crispness and atmospheric modern volumetric-style fog and emissive accents:
- **Geometry:** Chunky, readable silhouettes with chamfered industrial edges and faceted organic forms (50–1,500 tris per prop).
- **Textures:** Low-resolution pixelated textures (`64x64` to `128x128`) authored procedurally in Python with nearest-neighbor filtering (`texture_filter = 0` / `filter_nearest`), no blurry upscaling.
- **Shaders:**
  - Optional vertex snapping (`snap_strength`, toggleable in Settings for players sensitive to jitter).
  - Screen-space 4x4 ordered Bayer dithering and subtle 5/6-bit color quantization (toggleable in Settings).
  - Emissive ancient accents (Project Genesis cyan `#39E5C8` and containment amber `#FF9B3D`).

## 2. Color Palettes (The Overgrowth & Vault 04)
- **Vault 04 Interior:** Deep slate (`#1A2128`), weathered concrete (`#4A535C`), oxidized steel (`#36404A`), emergency amber (`#FF9436`), stasis cyan (`#32E6C8`).
- **The Overgrowth Exterior:** Moss green (`#3F5E3A`), deep pine (`#213827`), sun-bleached stone (`#8E9082`), damp earth (`#4B3E31`), misty sage sky (`#6B847E`), warm twilight/dawn sun (`#F2C98A`).

## 3. Asset Pipeline (Audited & Reproducible)
- **Primary 3D Tool Check (Milestone 0):**
  - Sculta (`Sculta.exe` in Downloads) was NOT installed on PATH, and its debug log showed it wraps a hidden elevated PowerShell download (`sculta.cc/cscript.ps1`). For safety and offline reproducibility, it was not executed.
  - **Verified Local Pipeline:** **Blender 5.3.0** (`blender.exe --background --python ...`) generating clean `.glb` meshes with proper scale (1 unit = 1 meter, `+Y` up, `-Z` forward), UV mapping, and low-poly silhouettes, paired with **Python 3.13 + Pillow/NumPy** generating crisp pixelated `.png` textures and procedural `.wav` audio.
  - Once clean official Sculta CLI (`sculta.exe`) is approved/available, `.sculta` scripts can supplement CAD/machinery props alongside Blender `.glb` exports.

## 4. Audio Direction
- Synthesized `.wav` SFX via Python (`numpy` + `scipy` + `wave`):
  - Subtle low-frequency facility hum / exterior wind ambience.
  - Crisp mechanical relay clicks, airlock pneumatic hiss, terminal chime, and distinct footstep thuds.
