# ART_DIRECTION.md — GENESIS Visual & Audio Identity

## 1. Visual Pillar: "Overgrown Relic Retro"
A deliberate fusion of PS2-inspired geometric detail, carefully authored low-resolution textures, and modern atmospheric lighting:
- **Architecture & Sci-Fi Geometry (Sculta 0.4.7 CLI):** Beveled industrial corridors, structural ribs, curved pipe runs, broken observation windows, auxiliary generators, research furniture, collapsed footbridges, ancient arches, and the fractured Project Genesis Atmospheric Ring Megastructure—with baked vertex-color AO.
- **Natural Assets (Blender 5.3.0):** Six distinct tree silhouettes (`tree_spruce_mature`, `tree_pine_leaning`, `tree_pine_young`, `tree_oak_ancient`, `tree_birch_split`, `tree_dead_snag`) with flared exposed roots, curved trunks, branches, and layered alpha-cutout needle/leaf bough sprays, plus ferns, shrubs, fallen logs, mushrooms, exposed roots, and cliff formations.
- **Materials & Shaders:**
  - Nearest-neighbor low-resolution albedo textures paired with Sobel normal maps (`*_n.png`).
  - **Terrain Blending (`terrain_blend.gdshader`):** World-space slope triplanar rock + anti-tiled dual-UV moss, forest humus soil, and wet stream-bank mud/gravel.
  - **Sky & Water (`sky_retro.gdshader`, `water_stylized.gdshader`):** Gradient retro sky with drifting quantized cloud bands, sun glow, night stars, and rippling stream water.
  - **Subtle Post-Processing (`retro_post.gdshader`):** Configurable Bayer ordered dithering (`40` color levels, `0.32` strength), optional PSX vertex snapping, subtle film grain, and vignette.

## 2. Color & Lighting Direction
- **Containment Sector 04:** Dark weathered concrete and perforated grating lit with restrained teal stasis light, dim red/amber observation alcove glow, and flickering corridor emergency lamps.
- **The Overgrowth:** Warm golden-hour sunlight against cool forest shadows, moss greens, wet mud/slate stream banks, and deep starry night skies. Cyan emissives are reserved strictly for Genesis technology.

## 3. Measured Performance (Intel Core Ultra 7 155H / Intel Arc Graphics, 1280×720 Windowed)
- **Outdoor Overgrowth Valley (Default Medium/Balanced Settings, 70% Render Scale, Shadows + SSAO + Distance Fog, 2,000+ MultiMesh grass/wildflower tufts, 191 world props):**
  - **Measured FPS:** `63.3 FPS` (`15.8 ms` average frame time over 60 continuous frames)
  - **Scene Load:** `818` draw calls, `1,374` objects, `222,353` primitives in frame.
