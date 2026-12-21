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
- **Sculta 0.4.7 CLI (`sculta.exe`):** Verified standalone binary (`%LOCALAPPDATA%\sculta\bin\sculta.exe`) for declarative CAD/hard-surface `.sculta` scripts (`sculta eval --strict --scene --out ...glb`), with preview renders via `sculta render`.
- **Blender 5.3.0 (`blender.exe --background --python ...`):** Complements Sculta for textured low-poly organic/environmental assets (pine trees, boulder clusters, UV-mapped industrial props).
- **Python 3.13 + Pillow/NumPy/SciPy:** Generates crisp nearest-neighbor pixelated `.png` textures and procedural `.wav` audio.

## 4. Audio Direction
- Synthesized `.wav` SFX via Python (`numpy` + `scipy` + `wave`):
  - Subtle low-frequency facility hum / exterior wind ambience.
  - Crisp mechanical relay clicks, airlock pneumatic hiss, terminal chime, and distinct footstep thuds.
