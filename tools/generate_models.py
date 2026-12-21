"""Generate organic low-poly trees, bushes, logs, and cliff/boulder formations via Blender 5.3."""
import math
import random
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT = Path(__file__).resolve().parent.parent
MODEL_DIR = ROOT / "assets" / "models"
TEX_DIR = ROOT / "assets" / "textures"
MODEL_DIR.mkdir(parents=True, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    color: tuple[float, float, float, float],
    roughness: float = 0.88,
    metallic: float = 0.0,
    tex_name: str | None = None,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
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
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.cube_project(cube_size=1.8)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)

    out_path = str(MODEL_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Blender -> {filename}")


def build_bent_trunk(
    name: str,
    height: float,
    r_bottom: float,
    r_top: float,
    bend: Vector,
    mat: bpy.types.Material,
    segs_z: int = 6,
    sides: int = 7,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()

    rings = []
    for i in range(segs_z + 1):
        t = i / segs_z
        z = t * height
        r = r_bottom * (1.0 - t) + r_top * t
        offset = bend * (t * t)
        ring = []
        for s in range(sides):
            ang = (s / sides) * math.tau + t * 0.25
            vx = offset.x + math.cos(ang) * r
            vy = offset.y + math.sin(ang) * r
            ring.append(bm.verts.new((vx, vy, z)))
        rings.append(ring)

    for i in range(segs_z):
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    bm.faces.new(rings[-1])
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    return obj


def add_irregular_bough(
    name: str,
    loc: tuple[float, float, float],
    scale_xyz: tuple[float, float, float],
    rot_xyz: tuple[float, float, float],
    mat: bpy.types.Material,
    rng: random.Random,
    droop: float = 0.25,
) -> None:
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1.0, location=loc, rotation=rot_xyz)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale_xyz
    bpy.ops.object.transform_apply(scale=True)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        horiz = math.hypot(v.co.x, v.co.y)
        v.co.x *= 1.0 + rng.uniform(-0.28, 0.28)
        v.co.y *= 1.0 + rng.uniform(-0.28, 0.28)
        v.co.z = v.co.z * (1.0 + rng.uniform(-0.2, 0.2)) - horiz * droop
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.append(mat)


def build_pine_variant(filename: str, seed: int, height: float, lean: Vector, bough_count: int) -> None:
    reset_scene()
    rng = random.Random(seed)
    bark = make_material("PineBark", (0.20, 0.15, 0.11, 1.0), roughness=0.94, tex_name="bark_pine.png")
    needle = make_material("PineNeedle", (0.16, 0.34, 0.18, 1.0), roughness=0.88, tex_name="foliage_pine.png")

    build_bent_trunk("Trunk", height, 0.27, 0.05, lean, bark, segs_z=6, sides=7)

    # Exposed crooked lower dead/live branches
    for b in range(3):
        bz = height * rng.uniform(0.28, 0.56)
        ang = rng.uniform(0, math.tau)
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=5,
            radius=0.055,
            depth=rng.uniform(0.8, 1.35),
            location=(math.cos(ang) * 0.45, math.sin(ang) * 0.45, bz),
            rotation=(math.radians(65), 0.0, ang + math.pi * 0.5),
        )
        br = bpy.context.active_object
        br.name = f"Branch_{b}"
        br.data.materials.append(bark)

    # Irregular overlapping bough clusters spiraling up the trunk
    for i in range(bough_count):
        t = i / max(1, bough_count - 1)
        z = height * (0.28 + 0.68 * t)
        trunk_off = lean * (z / height) ** 2
        rad = (1.15 - t * 0.76) * rng.uniform(1.05, 1.55)
        ang = i * 2.25 + rng.uniform(-0.35, 0.35)
        dist = (1.0 - t * 0.78) * rng.uniform(0.42, 0.95)
        bx = trunk_off.x + math.cos(ang) * dist
        by = trunk_off.y + math.sin(ang) * dist
        add_irregular_bough(
            f"Bough_{i}",
            (bx, by, z),
            (rad, rad * rng.uniform(0.82, 1.15), rng.uniform(0.36, 0.56)),
            (rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), ang),
            needle,
            rng,
            droop=0.26,
        )

    # Irregular crown top cluster
    crown_pos = lean + Vector((0.0, 0.0, height + 0.15))
    add_irregular_bough("CrownTop", tuple(crown_pos), (0.62, 0.56, 0.85), (0.08, -0.05, 0.4), needle, rng, droop=0.14)
    finalize_and_export(filename)


def build_dead_snag() -> None:
    reset_scene()
    bark = make_material("SnagBark", (0.24, 0.21, 0.18, 1.0), roughness=0.95, tex_name="bark_pine.png")
    build_bent_trunk("SnagTrunk", 5.2, 0.26, 0.08, Vector((0.45, -0.25, 0.0)), bark, segs_z=6, sides=6)
    limbs = [
        ((0.45, 0.1, 2.3), 1.4, (0.95, 0.1, 0.4)),
        ((-0.38, -0.22, 3.1), 1.25, (-0.9, 0.2, -0.5)),
        ((0.25, -0.3, 4.1), 1.1, (0.7, -0.4, 1.1)),
    ]
    for i, (loc, length, rot) in enumerate(limbs):
        bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.065, depth=length, location=loc, rotation=rot)
        l_obj = bpy.context.active_object
        l_obj.name = f"SnagLimb_{i}"
        l_obj.data.materials.append(bark)
    finalize_and_export("dead_snag.glb")


def build_fallen_log() -> None:
    reset_scene()
    bark = make_material("LogBark", (0.20, 0.16, 0.12, 1.0), roughness=0.95, tex_name="bark_pine.png")
    moss = make_material("LogMoss", (0.20, 0.34, 0.18, 1.0), roughness=0.92, tex_name="moss_ground.png")
    bpy.ops.mesh.primitive_cylinder_add(vertices=7, radius=0.26, depth=4.4, location=(0, 0, 0.22), rotation=(0, math.radians(88), 0.12))
    trunk = bpy.context.active_object
    trunk.name = "FallenTrunk"
    trunk.data.materials.append(bark)
    # Moss patches along top
    for i, px in enumerate((-1.1, 0.2, 1.3)):
        add_irregular_bough(f"LogMoss_{i}", (px, 0.0, 0.44), (0.65, 0.28, 0.14), (0, 0, i * 0.6), moss, random.Random(90 + i), droop=0.05)
    finalize_and_export("fallen_log.glb")


def build_bush_variant(filename: str, seed: int, count: int, span: float) -> None:
    reset_scene()
    rng = random.Random(seed)
    leaf = make_material("BushLeaf", (0.18, 0.36, 0.19, 1.0), roughness=0.9, tex_name="foliage_pine.png")
    for i in range(count):
        ang = (i / count) * math.tau + rng.uniform(-0.3, 0.3)
        dist = rng.uniform(0.1, span)
        add_irregular_bough(
            f"BushCluster_{i}",
            (math.cos(ang) * dist, math.sin(ang) * dist, rng.uniform(0.28, 0.58)),
            (rng.uniform(0.45, 0.72), rng.uniform(0.42, 0.68), rng.uniform(0.32, 0.55)),
            (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), ang),
            leaf,
            rng,
            droop=0.18,
        )
    finalize_and_export(filename)


def build_rock_variant(filename: str, seed: int, parts: list[tuple[tuple[float, float, float], tuple[float, float, float]]], tex: str) -> None:
    reset_scene()
    rng = random.Random(seed)
    rock = make_material("RockMat", (0.30, 0.33, 0.31, 1.0), roughness=0.92, tex_name=tex)
    for i, (loc, sc) in enumerate(parts):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.9, location=loc)
        obj = bpy.context.active_object
        obj.name = f"Rock_{i}"
        obj.scale = sc
        bpy.ops.object.transform_apply(scale=True)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        for v in bm.verts:
            v.co.x *= 1.0 + rng.uniform(-0.22, 0.22)
            v.co.y *= 1.0 + rng.uniform(-0.22, 0.22)
            v.co.z = max(-0.15, v.co.z * (1.0 + rng.uniform(-0.18, 0.18)))
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.materials.append(rock)
    finalize_and_export(filename)


if __name__ == "__main__":
    build_pine_variant("pine_tree_a.glb", seed=101, height=6.8, lean=Vector((0.35, 0.15, 0.0)), bough_count=10)
    build_pine_variant("pine_tree_b.glb", seed=202, height=7.6, lean=Vector((-0.45, 0.25, 0.0)), bough_count=11)
    build_pine_variant("pine_tree_c.glb", seed=303, height=5.8, lean=Vector((0.20, -0.35, 0.0)), bough_count=9)
    build_dead_snag()
    build_fallen_log()
    build_bush_variant("fern_bush_a.glb", seed=401, count=5, span=0.45)
    build_bush_variant("fern_bush_b.glb", seed=402, count=7, span=0.62)
    build_rock_variant(
        "boulder_a.glb",
        seed=501,
        parts=[((0.0, 0.0, 0.55), (1.3, 1.1, 0.85)), ((0.95, 0.35, 0.35), (0.8, 0.7, 0.55))],
        tex="moss_ground.png",
    )
    build_rock_variant(
        "boulder_b.glb",
        seed=502,
        parts=[((0.0, 0.0, 0.7), (1.6, 1.0, 1.1)), ((-1.0, -0.4, 0.4), (0.9, 0.9, 0.65)), ((0.8, -0.5, 0.35), (0.7, 0.75, 0.5))],
        tex="cliff_rock.png",
    )
    build_rock_variant(
        "cliff_outcrop.glb",
        seed=503,
        parts=[((0.0, 0.0, 2.2), (3.8, 2.4, 3.4)), ((-2.4, 0.5, 1.4), (2.4, 2.0, 2.2)), ((2.5, -0.4, 1.6), (2.6, 2.1, 2.5))],
        tex="cliff_rock.png",
    )
