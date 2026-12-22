"""Generate low-poly primitive survival tool & resource models (stone_hatchet.glb, wood_log.glb) via Blender 5.3."""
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


def make_mat(name: str, tex_name: str, tint: tuple[float, float, float], roughness: float = 0.9) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    tex_path = TEX_DIR / tex_name
    if tex_path.exists():
        img = bpy.data.images.load(str(tex_path), check_existing=True)
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        tex_node.interpolation = "Closest"
        mix_node = nt.nodes.new("ShaderNodeMix")
        mix_node.data_type = "RGBA"
        mix_node.blend_type = "MULTIPLY"
        mix_node.inputs["Factor"].default_value = 1.0
        mix_node.inputs[7].default_value = (*tint, 1.0)
        nt.links.new(tex_node.outputs["Color"], mix_node.inputs[6])
        nt.links.new(mix_node.outputs[2], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    return mat


def cube_uv(obj: bpy.types.Object, size: float = 0.5) -> None:
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=size)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def export_glb(filename: str) -> None:
    out_path = str(MODEL_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Blender -> {filename}")


def build_stone_hatchet() -> None:
    reset_scene()
    rng = random.Random(303)
    wood_mat = make_mat("HatchetWood", "bark_hardwood.png", (0.88, 0.72, 0.54), roughness=0.88)
    flint_mat = make_mat("HatchetFlint", "cliff_rock.png", (0.42, 0.45, 0.48), roughness=0.68)
    vine_mat = make_mat("HatchetVine", "moss_ground.png", (0.72, 0.66, 0.42), roughness=0.92)

    # 1. Organic branch handle along +Y (origin at grip, top at Y = 0.42)
    handle_mesh = bpy.data.meshes.new("Handle")
    handle_obj = bpy.data.objects.new("Handle", handle_mesh)
    bpy.context.scene.collection.objects.link(handle_obj)
    bm = bmesh.new()
    pts = [
        Vector((0.0, -0.08, 0.008)),
        Vector((0.002, 0.02, 0.002)),
        Vector((-0.002, 0.14, -0.004)),
        Vector((0.003, 0.27, -0.006)),
        Vector((0.0, 0.39, 0.004)),
        Vector((0.0, 0.43, 0.008)),
    ]
    rads = [0.021, 0.017, 0.016, 0.019, 0.024, 0.020]
    sides = 7
    rings = []
    for idx, pt in enumerate(pts):
        tang = (pts[idx + 1] - pt).normalized() if idx < len(pts) - 1 else (pt - pts[idx - 1]).normalized()
        side_a = tang.cross(Vector((1, 0, 0))).normalized()
        side_b = tang.cross(side_a).normalized()
        ring = []
        for s in range(sides):
            ang = (s / sides) * math.tau
            jitter = 1.0 + rng.uniform(-0.08, 0.08)
            ring.append(bm.verts.new(pt + (side_a * math.cos(ang) + side_b * math.sin(ang)) * (rads[idx] * jitter)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bm.to_mesh(handle_mesh)
    bm.free()
    handle_obj.data.materials.append(wood_mat)
    cube_uv(handle_obj, 0.45)

    # 2. Chipped triangular flint blade protruding toward -Z (cutting edge at -Z)
    blade_mesh = bpy.data.meshes.new("FlintBlade")
    blade_obj = bpy.data.objects.new("FlintBlade", blade_mesh)
    bpy.context.scene.collection.objects.link(blade_obj)
    bm = bmesh.new()
    # Profile from butt (+Z) to sharp bevel edge (-Z), Y centered around 0.35
    y0 = 0.355
    butt_t = bm.verts.new(Vector((0.0, y0 + 0.022, 0.042)))
    butt_b = bm.verts.new(Vector((0.0, y0 - 0.020, 0.042)))
    mid_lt = bm.verts.new(Vector((-0.020, y0 + 0.030, -0.010)))
    mid_rt = bm.verts.new(Vector((0.020, y0 + 0.030, -0.010)))
    mid_lb = bm.verts.new(Vector((-0.019, y0 - 0.028, -0.012)))
    mid_rb = bm.verts.new(Vector((0.019, y0 - 0.028, -0.012)))
    edge_t = bm.verts.new(Vector((0.0, y0 + 0.046, -0.118)))
    edge_m = bm.verts.new(Vector((0.0, y0 + 0.002, -0.128)))
    edge_b = bm.verts.new(Vector((0.0, y0 - 0.042, -0.112)))

    # Faceted knapped faces
    faces = [
        (butt_t, mid_lt, mid_rt),
        (butt_b, mid_rb, mid_lb),
        (butt_t, butt_b, mid_lb, mid_lt),
        (butt_t, mid_rt, mid_rb, butt_b),
        (mid_lt, edge_t, mid_rt),
        (mid_lb, mid_rb, edge_b),
        (mid_lt, mid_lb, edge_m, edge_t),
        (mid_lt, edge_b, mid_lb) if False else (mid_lb, edge_b, edge_m),
        (mid_rt, edge_t, edge_m, mid_rb),
        (mid_rb, edge_m, edge_b),
    ]
    for f in faces:
        bm.faces.new(f)
    bm.normal_update()
    bm.to_mesh(blade_mesh)
    bm.free()
    blade_obj.data.materials.append(flint_mat)
    cube_uv(blade_obj, 0.3)

    # 3. Criss-cross vine lashing wraps around head & split shaft
    lash_mesh = bpy.data.meshes.new("VineLashing")
    lash_obj = bpy.data.objects.new("VineLashing", lash_mesh)
    bpy.context.scene.collection.objects.link(lash_obj)
    bm = bmesh.new()
    wrap_specs = [
        (Vector((0, 0.355, 0.0)), (0.028, 0.014, 0.034), (0.38, 0.25, 0.0)),
        (Vector((0, 0.355, 0.0)), (0.028, 0.014, 0.034), (-0.38, -0.25, 0.0)),
        (Vector((0, 0.320, 0.002)), (0.026, 0.016, 0.026), (0.08, 0.0, 0.0)),
        (Vector((0, 0.386, 0.004)), (0.026, 0.014, 0.026), (-0.08, 0.0, 0.0)),
    ]
    for center, sc, rot in wrap_specs:
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        for v in res["verts"]:
            v.co.x *= sc[0]
            v.co.y *= sc[1]
            v.co.z *= sc[2]
            # simple Euler X then Y
            cy, sy = math.cos(rot[0]), math.sin(rot[0])
            ny = v.co.y * cy - v.co.z * sy
            nz = v.co.y * sy + v.co.z * cy
            v.co.y, v.co.z = ny, nz
            cz, sz = math.cos(rot[1]), math.sin(rot[1])
            nx = v.co.x * cz - v.co.y * sz
            ny2 = v.co.x * sz + v.co.y * cz
            v.co.x, v.co.y = nx, ny2
            v.co += center
    bm.to_mesh(lash_mesh)
    bm.free()
    lash_obj.data.materials.append(vine_mat)
    cube_uv(lash_obj, 0.25)

    export_glb("stone_hatchet.glb")


def build_wood_log() -> None:
    reset_scene()
    rng = random.Random(304)
    bark_mat = make_mat("LogBark", "bark_hardwood.png", (0.86, 0.72, 0.56), roughness=0.92)
    cut_mat = make_mat("LogEnd", "forest_soil.png", (1.28, 1.06, 0.76), roughness=0.86)

    mesh = bpy.data.meshes.new("WoodLog")
    obj = bpy.data.objects.new("WoodLog", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(bark_mat)
    obj.data.materials.append(cut_mat)

    bm = bmesh.new()
    length = 0.54
    sides = 9
    rings = []
    for k, z_pos in enumerate([-length * 0.5, -length * 0.15, length * 0.18, length * 0.5]):
        ring = []
        base_r = 0.095 if k in (1, 2) else 0.091
        for s in range(sides):
            ang = (s / sides) * math.tau
            r = base_r * (1.0 + rng.uniform(-0.07, 0.08))
            ring.append(bm.verts.new(Vector((math.cos(ang) * r, math.sin(ang) * r + 0.088, z_pos))))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
            f.material_index = 0
    cap_a = bm.faces.new(rings[0][::-1])
    cap_a.material_index = 1
    cap_b = bm.faces.new(rings[-1])
    cap_b.material_index = 1
    bm.to_mesh(mesh)
    bm.free()
    cube_uv(obj, 0.6)
    export_glb("wood_log.glb")


if __name__ == "__main__":
    build_stone_hatchet()
    build_wood_log()
