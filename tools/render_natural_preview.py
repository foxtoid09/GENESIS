"""Render a preview sheet of the 6 new tree models and forest flora via Blender 5.3."""
import math
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent.parent
MODEL_DIR = ROOT / "assets" / "models"
OUT_PNG = ROOT / "tools" / "natural_assets_preview.png"

bpy.ops.wm.read_factory_settings(use_empty=True)
world = bpy.data.worlds.new("Preview")
bpy.context.scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.16, 0.22, 0.24, 1.0)

bpy.ops.object.light_add(type="SUN", location=(10, -10, 15))
sun = bpy.context.active_object
sun.data.energy = 3.2
sun.rotation_euler = (math.radians(48), math.radians(10), math.radians(35))

bpy.ops.mesh.primitive_plane_add(size=45.0, location=(0, 0, 0))
plane = bpy.context.active_object
pmat = bpy.data.materials.new("Ground")
pmat.use_nodes = True
pmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.12, 0.16, 0.12, 1.0)
plane.data.materials.append(pmat)

placements = [
    ("tree_spruce_mature.glb", (-10.0, 2.0, 0.0), 0.72),
    ("tree_pine_leaning.glb", (-5.8, 2.0, 0.0), 0.75),
    ("tree_pine_young.glb", (-2.2, 0.0, 0.0), 0.9),
    ("tree_oak_ancient.glb", (2.0, 2.2, 0.0), 0.72),
    ("tree_birch_split.glb", (6.5, 2.0, 0.0), 0.75),
    ("tree_dead_snag.glb", (10.5, 2.0, 0.0), 0.75),
    ("fern_clump.glb", (-4.0, -3.5, 0.0), 1.4),
    ("shrub_bush.glb", (-1.0, -3.5, 0.0), 1.0),
    ("fallen_log.glb", (3.2, -3.5, 0.0), 0.8),
    ("mushroom_cluster.glb", (6.5, -3.5, 0.0), 2.5),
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

bpy.ops.object.camera_add(location=(0.0, -17.5, 5.2))
cam = bpy.context.active_object
cam.rotation_euler = (math.radians(78), 0.0, 0.0)
cam.data.lens = 28.0
bpy.context.scene.camera = cam

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.filepath = str(OUT_PNG)
bpy.ops.render.render(write_still=True)
