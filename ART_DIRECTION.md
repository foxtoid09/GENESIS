# ART_DIRECTION.md — GENESIS Visual & Audio Identity

## 1. Visual Pillar: "Overgrown Relic Retro"
A deliberate fusion of PS2-inspired geometric detail, carefully authored low-resolution textures, and modern Godot 4 Forward+ atmospheric lighting:
- **Architecture & Sci-Fi Geometry (Sculta 0.4.7 CLI):** 21 original models including pressurized corridors, structural ribs, curved pipe runs, broken observation windows, auxiliary generators, research furniture, collapsed footbridges, ancient arches, and the fractured Project Genesis Atmospheric Ring Megastructure—with baked vertex-color AO.
- **Natural Assets (Blender 5.3.0):** Six distinct tree silhouettes (`tree_spruce_mature`, `tree_pine_leaning`, `tree_pine_young`, `tree_oak_ancient`, `tree_birch_split`, `tree_dead_snag`) with flared exposed roots, curved trunks, branches, and layered alpha-cutout needle/leaf bough sprays, plus ferns, shrubs, fallen logs, mushrooms, exposed roots, and cliff formations.
- **Technical Art & Shaders:**
  - **Terrain (`terrain_blend.gdshader`):** World-space triplanar rock strata, anti-tiled dual-UV moss/soil/gravel splatting, height/slope moss accumulation, 2-tap parallax height offset, detail normal mapping, macro variation, and drifting cloud shadows.
  - **Vegetation (`VegetationScatter.gd` + `foliage_cutout.gdshader`):** MultiMesh GPU-instanced trees, ferns, shrubs, grass, and wildflowers with per-instance color variation, world-space wind gust waves + flutter, visibility-range LOD, and distant tree billboard impostors.
  - **Water (`water_stylized.gdshader`):** Flow-map directional animation, layered scrolling normal maps, real `DEPTH_TEXTURE` depth transparency, shoreline foam, and `SCREEN_TEXTURE` refraction.
  - **Lighting, GI & Atmosphere:** ACES tone mapping, 4-split Cascaded Shadow Maps, interior & exterior `ReflectionProbe`s, `OccluderInstance3D` bunker culling, localized `FogVolume` stream mist, depth-faded `GPUParticles3D` (steam, leaves, pollen), soft Fresnel god-ray shafts, native `Decal` grime/moss projections, and optional `SSIL` + `Volumetric Fog` on High.
  - **Retro Pipeline (`retro_post.gdshader` & `psx_surface.gdshader`):** Configurable render scale, Bayer ordered dithering, subtle film grain, nearest filtering, optional vertex snapping, and optional PS1 affine UV warping.

## 2. Measured Performance (`Intel Core Ultra 7 155H` / `Intel(R) Arc(TM) Graphics`, `1280×720` Windowed)
Measured over 45 continuous uninterrupted outdoor frames in The Overgrowth (`RenderingServer` CPU/GPU timers + Godot `Performance` monitors):
- **Medium Preset (Default — 70% Scale, 72m CSM Shadows, SSAO, Distance Fog, 85% Foliage):**
  - **`60.0 FPS`** (`16.66 ms` frame time, **`CPU: 1.55 ms`**, **`GPU: 10.85 ms`**, `774` draw calls, `1,045` objects, `179,968` primitives)
- **High Preset (85% Scale, 135m CSM Shadows, SSAO + SSIL + Volumetric Fog, 100% Foliage):**
  - **`59.9 FPS`** (`16.69 ms` frame time, **`CPU: 1.92 ms`**, **`GPU: 13.70 ms`**, `847` draw calls, `1,190` objects, `189,576` primitives)
