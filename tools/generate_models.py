"""Generate original retro low-poly 3D assets (.glb) via Blender 5.3 headless."""
import math
import random
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent
MODEL_DIR = ROOT / "assets" / "models"
TEX_DIR = ROOT / "assets" / "textures"
MODEL_DIR.mkdir(parents=True, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    color: tuple[float, float, float, float],
    roughness: float = 0.8,
    metallic: float = 0.0,
    emission: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
    tex_name: str | None = None,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if tex_name:
        tex_path = TEX_DIR / tex_name
        if tex_path.exists():
            img = bpy.data.images.load(str(tex_path), check_existing=True)
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = img
            tex_node.interpolation = "Closest"
            nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def finalize_and_export(filename: str) -> None:
    # Auto box-UV unwrap all mesh objects for crisp texture mapping
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.cube_project(cube_size=1.5)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)

    out_path = str(MODEL_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Exported {filename}")


def add_box(name: str, loc: tuple[float, float, float], size: tuple[float, float, float], mat: bpy.types.Material, rot=(0.0, 0.0, 0.0)) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    obj.data.materials.append(mat)
    return obj


def add_cyl(name: str, loc: tuple[float, float, float], radius: float, depth: float, verts: int, mat: bpy.types.Material) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def build_stasis_pod() -> None:
    reset_scene()
    hull = make_material("Hull", (0.24, 0.29, 0.33, 1.0), roughness=0.65, metallic=0.45, tex_name="rusted_hull.png")
    dark = make_material("DarkMetal", (0.12, 0.14, 0.17, 1.0), roughness=0.5, metallic=0.7)
    glow = make_material("StasisCyan", (0.2, 0.9, 0.8, 1.0), roughness=0.2, emission=(0.18, 0.92, 0.8), emission_strength=3.2, tex_name="emissive_cyan.png")

    add_cyl("PodBase", (0, 0, 0.16), 0.95, 0.32, 10, dark)
    add_cyl("PodPlinth", (0, 0, 0.36), 0.78, 0.12, 10, hull)
    # Back half-shell pillars
    for angle_deg in (-135, -90, -45, 0, 45, 90, 135):
        ang = math.radians(angle_deg + 180)
        px = math.cos(ang) * 0.68
        py = math.sin(ang) * 0.68
        add_box(f"PodRib_{angle_deg}", (px, py, 1.35), (0.16, 0.16, 1.9), hull, rot=(0, 0, ang))
    # Back armor plate
    add_box("PodBack", (0, 0.62, 1.35), (0.95, 0.18, 1.9), dark)
    # Glowing core strip inside
    add_box("PodCore", (0, 0.48, 1.35), (0.22, 0.08, 1.65), glow)
    # Top cap
    add_cyl("PodCap", (0, 0, 2.38), 0.88, 0.24, 10, hull)
    add_cyl("PodRing", (0, 0, 2.24), 0.76, 0.06, 10, glow)
    finalize_and_export("stasis_pod.glb")


def build_terminal_console() -> None:
    reset_scene()
    body = make_material("ConsoleBody", (0.22, 0.26, 0.29, 1.0), roughness=0.65, metallic=0.4, tex_name="rusted_hull.png")
    dark = make_material("ConsoleDark", (0.1, 0.12, 0.14, 1.0), roughness=0.5, metallic=0.6)
    screen = make_material("ConsoleScreen", (0.15, 0.85, 0.72, 1.0), roughness=0.15, emission=(0.18, 0.88, 0.75), emission_strength=2.6, tex_name="emissive_cyan.png")

    add_box("Pedestal", (0, 0, 0.45), (0.72, 0.5, 0.9), body)
    add_box("BaseFoot", (0, 0, 0.05), (0.86, 0.66, 0.1), dark)
    add_box("DeskSlope", (0, -0.05, 0.96), (0.82, 0.62, 0.16), body, rot=(math.radians(22), 0, 0))
    add_box("MonitorHood", (0, 0.12, 1.24), (0.76, 0.34, 0.44), dark, rot=(math.radians(-15), 0, 0))
    add_box("ScreenPanel", (0, -0.065, 1.21), (0.62, 0.04, 0.32), screen, rot=(math.radians(-15), 0, 0))
    finalize_and_export("terminal_console.glb")


def build_airlock_door() -> None:
    reset_scene()
    door = make_material("AirlockMetal", (0.26, 0.30, 0.33, 1.0), roughness=0.6, metallic=0.55, tex_name="rusted_hull.png")
    trim = make_material("AirlockTrim", (0.14, 0.16, 0.18, 1.0), roughness=0.5, metallic=0.7)
    amber = make_material("AmberStrip", (0.95, 0.58, 0.16, 1.0), roughness=0.3, emission=(0.95, 0.56, 0.15), emission_strength=2.2, tex_name="emissive_amber.png")

    # Door leaf centered at bottom (2.4m wide x 2.8m tall)
    add_box("DoorSlab", (0, 0, 1.4), (2.4, 0.24, 2.8), door)
    add_box("DoorCenterRib", (0, 0, 1.4), (0.32, 0.32, 2.65), trim)
    add_box("DoorBraceTop", (0, 0, 2.25), (2.28, 0.30, 0.22), trim)
    add_box("DoorBraceBot", (0, 0, 0.55), (2.28, 0.30, 0.22), trim)
    add_box("DoorAmberLight", (0, -0.15, 2.25), (1.6, 0.04, 0.08), amber)
    add_box("DoorAmberBack", (0, 0.15, 2.25), (1.6, 0.04, 0.08), amber)
    finalize_and_export("airlock_door.glb")


def build_monolith_pillar() -> None:
    reset_scene()
    stone = make_material("MonolithStone", (0.20, 0.23, 0.27, 1.0), roughness=0.88, metallic=0.08, tex_name="monolith_stone.png")
    glow = make_material("GenesisConduit", (0.18, 0.9, 0.78, 1.0), roughness=0.2, emission=(0.18, 0.9, 0.78), emission_strength=3.0, tex_name="emissive_cyan.png")

    add_box("Plinth", (0, 0, 0.25), (1.8, 1.8, 0.5), stone)
    add_box("LowerShaft", (0, 0, 1.9), (1.25, 1.25, 2.8), stone)
    add_box("UpperShaft", (0, 0, 4.1), (0.95, 0.95, 1.8), stone)
    add_box("Crown", (0, 0, 5.25), (0.65, 0.65, 0.6), stone)
    # Recessed conduit channels on all 4 sides
    add_box("ConduitNS", (0, 0, 2.75), (0.16, 1.32, 3.8), glow)
    add_box("ConduitEW", (0, 0, 2.75), (1.32, 0.16, 3.8), glow)
    finalize_and_export("monolith_pillar.glb")


def build_pine_tree() -> None:
    reset_scene()
    bark = make_material("PineBark", (0.22, 0.17, 0.13, 1.0), roughness=0.92, tex_name="bark_pine.png")
    needle = make_material("PineNeedles", (0.16, 0.34, 0.20, 1.0), roughness=0.86, tex_name="foliage_pine.png")

    add_cyl("Trunk", (0, 0, 1.4), 0.24, 2.8, 7, bark)
    tiers = [
        (2.4, 1.95, 2.0, 0.0),
        (3.5, 1.55, 1.8, 0.35),
        (4.5, 1.15, 1.6, 0.7),
        (5.4, 0.72, 1.4, 1.05),
    ]
    for idx, (z_c, rad, h, rot_z) in enumerate(tiers):
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=rad, radius2=0.08, depth=h, location=(0, 0, z_c), rotation=(0, 0, rot_z))
        cone = bpy.context.active_object
        cone.name = f"Canopy_{idx}"
        cone.data.materials.append(needle)
    finalize_and_export("pine_tree.glb")


def build_boulder_cluster() -> None:
    reset_scene()
    rock = make_material("MossRock", (0.28, 0.33, 0.28, 1.0), roughness=0.92, tex_name="moss_ground.png")
    rng = random.Random(42)

    specs = [
        ((0.0, 0.0, 0.55), (1.2, 1.0, 0.75)),
        ((0.85, 0.35, 0.35), (0.75, 0.7, 0.5)),
        ((-0.7, -0.4, 0.30), (0.65, 0.8, 0.45)),
    ]
    for i, (loc, sc) in enumerate(specs):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.8, location=loc)
        obj = bpy.context.active_object
        obj.name = f"Boulder_{i}"
        obj.scale = sc
        bpy.ops.object.transform_apply(scale=True)
        # Displace vertices slightly for organic faceted rock
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        for v in bm.verts:
            v.co.x *= 1.0 + rng.uniform(-0.18, 0.18)
            v.co.y *= 1.0 + rng.uniform(-0.18, 0.18)
            v.co.z = max(0.0, v.co.z * (1.0 + rng.uniform(-0.15, 0.15)))
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.materials.append(rock)
    finalize_and_export("boulder_cluster.glb")


def build_relay_pylon() -> None:
    reset_scene()
    steel = make_material("PylonSteel", (0.25, 0.28, 0.30, 1.0), roughness=0.72, metallic=0.5, tex_name="rusted_hull.png")
    beacon = make_material("BeaconAmber", (0.96, 0.58, 0.16, 1.0), roughness=0.2, emission=(0.98, 0.55, 0.12), emission_strength=4.0, tex_name="emissive_amber.png")

    # 4 tapered legs meeting at 13m high + crossbars + beacon tip
    leg_offsets = [(-1.1, -1.1), (1.1, -1.1), (1.1, 1.1), (-1.1, 1.1)]
    for i, (lx, ly) in enumerate(leg_offsets):
        tilt_x = ly * 0.062
        tilt_y = -lx * 0.062
        add_box(f"Leg_{i}", (lx * 0.62, ly * 0.62, 6.2), (0.24, 0.24, 12.6), steel, rot=(tilt_x, tilt_y, 0))
    for h_idx, zh in enumerate((3.0, 6.5, 10.0)):
        span = 2.0 - h_idx * 0.45
        add_box(f"RingA_{h_idx}", (0, 0, zh), (span, 0.18, 0.22), steel)
        add_box(f"RingB_{h_idx}", (0, 0, zh), (0.18, span, 0.22), steel)
    add_box("Spire", (0, 0, 13.0), (0.26, 0.26, 2.2), steel)
    add_box("BeaconLamp", (0, 0, 14.2), (0.36, 0.36, 0.36), beacon)
    finalize_and_export("relay_pylon.glb")


def build_crate_supply() -> None:
    reset_scene()
    hull = make_material("CrateBody", (0.28, 0.34, 0.30, 1.0), roughness=0.7, metallic=0.3, tex_name="rusted_hull.png")
    trim = make_material("CrateTrim", (0.14, 0.16, 0.18, 1.0), roughness=0.55, metallic=0.5)
    add_box("CrateMain", (0, 0, 0.35), (0.9, 0.65, 0.7), hull)
    add_box("CrateLid", (0, 0, 0.72), (0.94, 0.69, 0.08), trim)
    add_box("CrateBandL", (-0.32, 0, 0.36), (0.08, 0.68, 0.74), trim)
    add_box("CrateBandR", (0.32, 0, 0.36), (0.08, 0.68, 0.74), trim)
    finalize_and_export("crate_supply.glb")


if __name__ == "__main__":
    build_stasis_pod()
    build_terminal_console()
    build_airlock_door()
    build_monolith_pillar()
    build_pine_tree()
    build_boulder_cluster()
    build_relay_pylon()
    build_crate_supply()
