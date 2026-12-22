# ART_DIRECTION.md — GENESIS Visual & Audio Identity

## 1. Visual Pillar: "Overgrown Relic Retro"
A deliberate fusion of PS2-inspired geometric detail, carefully authored low-resolution textures, and modern Godot 4 Forward+ atmospheric lighting:
- **Architecture, Sci-Fi & Geological Geometry (Sculta 0.4.7 CLI):** 23 original models including pressurized corridors, structural ribs, curved pipe runs, broken observation windows, auxiliary generators, research furniture, collapsed footbridges, ancient arches, stratified `cliff_ledge` & `boulder_cluster_crag` formations, and the layered Project Genesis Atmospheric Ring Megastructure—with baked vertex-color AO.
- **Natural Assets (Blender 5.3.0):** Six distinct tree silhouettes (`tree_spruce_mature`, `tree_pine_leaning`, `tree_pine_young`, `tree_oak_ancient`, `tree_birch_split`, `tree_dead_snag`) with flared exposed roots, curved trunks, branches, and layered alpha-cutout needle/leaf bough sprays, plus ferns, shrubs, fallen logs, mushrooms, exposed roots, and cliff formations.
- **Technical Art & Shaders:**
  - **Terrain (`terrain_blend.gdshader`):** World-space triplanar rock strata, anti-tiled dual-UV moss/soil/gravel splatting, height/slope moss accumulation, 2-tap parallax height offset, detail normal mapping, macro variation, and drifting cloud shadows.
  - **Vegetation (`VegetationScatter.gd` + `foliage_cutout.gdshader`):** MultiMesh GPU-instanced trees, ferns, shrubs, grass, and wildflowers with per-instance color variation, world-space wind gust waves + flutter, visibility-range LOD, and distant tree billboard impostors.
  - **Water (`water_stylized.gdshader`):** Flow-map directional animation, layered scrolling normal maps, real `DEPTH_TEXTURE` depth transparency, shoreline foam, and `SCREEN_TEXTURE` refraction.
  - **Lighting, GI & Atmosphere:** ACES tone mapping, 4-split Cascaded Shadow Maps, interior & exterior `ReflectionProbe`s, `OccluderInstance3D` bunker culling, localized `FogVolume` stream mist, depth-faded `GPUParticles3D` (steam, leaves, pollen), soft Fresnel god-ray shafts, native `Decal` grime/moss projections, and optional `SSIL` + `Volumetric Fog` on High.
  - **Retro Pipeline (`retro_post.gdshader` & `psx_surface.gdshader`):** Configurable render scale, Bayer ordered dithering, subtle film grain, nearest filtering, optional vertex snapping, and optional PS1 affine UV warping.

## 2. Measured Performance (`Intel Core Ultra 7 155H` / `Intel(R) Arc(TM) Graphics`, `1280×720` Windowed)
Measured over 45 continuous uninterrupted outdoor frames in The Overgrowth (`RenderingServer` CPU/GPU timers + Godot `Performance` monitors):
- **Medium Preset (Default — 70% Scale, 72m CSM Shadows, SSAO, Distance Fog, 85% Foliage, High Water):**
  - **`60.0 FPS`** (`16.67 ms` frame time, **`CPU: 2.02 ms`**, **`GPU: 10.06 ms`**, `596` draw calls, `821` objects, `172,811` primitives)
- **High Preset (85% Scale, 135m CSM Shadows, SSAO + SSIL + Volumetric Fog, 100% Foliage, High Water):**
  - **`60.0 FPS`** (`16.68 ms` frame time, **`CPU: 2.65 ms`**, **`GPU: 9.73 ms`**, `730` draw calls, `1,026` objects, `186,417` primitives)

## Awakening visual pass

Use the opening valley as the current reference for the nature pivot. Keep the cave cool and shadowed, with a warm edge on the stone and soft blue distance haze. Reserve high bloom for the fracture and first exposure to daylight. Keep the water muted, the deer tawny and the foreground vegetation low enough to see the bank from the standing camera. Review the fracture at 13 and 17.5 seconds, both palms around 43 seconds, and the handoff at 58 seconds. Preserve the existing beat times.

## Cinematic reveal

Keep the cool cave, warm grazing sun, scanned stones and tawny deer. The first fault should read as a dark rock surface parting to show daylight through an uneven seam. The first detached piece gives a brief view onto the valley. Preserve the pause between that movement and the collapse. At the reveal the camera follows two steps and rises toward the layered ridges before settling on the hands. Mineral coverage should break up the skin along the palms and wrist and retreat during flexion.
