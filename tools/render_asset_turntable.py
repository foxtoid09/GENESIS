"""Render a preview sheet of all generated GLB models via Blender 5.3."""
import math
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent.parent
MODEL_DIR = ROOT / "assets" / "models"
OUT_PNG = ROOT / "tools" / "asset_preview_sheet.png"

bpy.ops.wm.read_factory_settings(use_empty=True)

# Lighting & misty backdrop
world = bpy.data.worlds.new("PreviewWorld")
bpy.context.scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs["Color"].default_value = (0.07, 0.10, 0.11, 1.0)
    bg.inputs["Strength"].default_value = 1.0

bpy.ops.object.light_add(type="SUN", location=(6, -6, 12))
sun = bpy.context.active_object
sun.data.energy = 3.2
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))

bpy.ops.object.light_add(type="AREA", location=(-4, -5, 5))
fill = bpy.context.active_object
fill.data.energy = 120.0
fill.data.color = (0.5, 0.9, 0.85)

# Ground plane
bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0, 0, 0))
plane = bpy.context.active_object
pmat = bpy.data.materials.new("Ground")
pmat.use_nodes = True
pmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.11, 0.14, 0.13, 1.0)
pmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
plane.data.materials.append(pmat)

placements = [
    ("stasis_pod.glb", (-5.5, 0.0, 0.0), 0.7),
    ("terminal_console.glb", (-3.2, 0.0, 0.0), 0.9),
    ("airlock_door.glb", (-0.8, 0.2, 0.0), 0.65),
    ("crate_supply.glb", (1.4, -0.3, 0.0), 0.9),
    ("boulder_cluster.glb", (3.6, 0.0, 0.0), 0.85),
    ("monolith_pillar.glb", (-3.5, 4.5, 0.0), 0.7),
    ("pine_tree.glb", (0.5, 4.8, 0.0), 0.75),
    ("relay_pylon.glb", (4.8, 6.0, 0.0), 0.45),
]

for fname, loc, sc in placements:
    p = MODEL_DIR / fname
    if not p.exists():
        continue
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(p))
    imported = [o for o in bpy.context.scene.objects if o not in before]
    parent = bpy.data.objects.new(fname, None)
    bpy.context.scene.collection.objects.link(parent)
    for o in imported:
        if o.parent is None:
            o.parent = parent
    parent.location = loc
    parent.scale = (sc, sc, sc)

# Camera
bpy.ops.object.camera_add(location=(0.2, -11.5, 4.4))
cam = bpy.context.active_object
cam.rotation_euler = (math.radians(74), 0.0, 0.0)
cam.data.lens = 30.0
bpy.context.scene.camera = cam

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.filepath = str(OUT_PNG)
bpy.ops.render.render(write_still=True)
print(f"Rendered {OUT_PNG}")
