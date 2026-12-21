"""Generate 6 distinct organic trees (trunks, roots, branches, alpha-cutout bough cards) + forest flora/rocks."""
import math
import random
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector, Euler

ROOT = Path(__file__).resolve().parent.parent
MODEL_DIR = ROOT / "assets" / "models"
TEX_DIR = ROOT / "assets" / "textures"
MODEL_DIR.mkdir(parents=True, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_opaque_mat(name: str, tex_name: str, roughness: float = 0.9) -> bpy.types.Material:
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
        nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def make_cutout_mat(name: str, tex_name: str, tint: tuple[float, float, float] = (1.0, 1.0, 1.0)) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.88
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
        nt.links.new(tex_node.outputs["Alpha"], bsdf.inputs["Alpha"])
    mat.blend_method = "CLIP" if hasattr(mat, "blend_method") else "OPAQUE"
    mat.alpha_threshold = 0.45 if hasattr(mat, "alpha_threshold") else 0.5
    return mat


def build_tapered_limb(
    bm: bmesh.types.BMesh,
    points: list[Vector],
    radii: list[float],
    sides: int = 6,
) -> None:
    rings = []
    for idx, pt in enumerate(points):
        if idx < len(points) - 1:
            tangent = (points[idx + 1] - pt).normalized()
        else:
            tangent = (pt - points[idx - 1]).normalized()
        up_ref = Vector((1, 0, 0)) if abs(tangent.z) > 0.9 else Vector((0, 0, 1))
        side_a = tangent.cross(up_ref).normalized()
        side_b = tangent.cross(side_a).normalized()
        r = radii[idx]
        ring = []
        for s in range(sides):
            ang = (s / sides) * math.tau
            v_pos = pt + (side_a * math.cos(ang) + side_b * math.sin(ang)) * r
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
    bm.faces.new(rings[-1])


def add_roots_and_trunk(
    name: str,
    height: float,
    r_base: float,
    r_top: float,
    lean: Vector,
    mat: bpy.types.Material,
    rng: random.Random,
    root_count: int = 4,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()

    segs = 6
    pts = []
    rads = []
    for i in range(segs + 1):
        t = i / segs
        wobble = Vector((math.sin(t * 4.2 + seed_offset(rng)) * 0.08, math.cos(t * 3.6) * 0.08, 0.0)) * t
        pts.append(Vector((0, 0, t * height)) + lean * (t * t) + wobble)
        rads.append(r_base * (1.0 - t) + r_top * t)
    build_tapered_limb(bm, pts, rads, sides=7)

    # Flared exposed surface roots
    for r_idx in range(root_count):
        ang = (r_idx / root_count) * math.tau + rng.uniform(-0.35, 0.35)
        dir_v = Vector((math.cos(ang), math.sin(ang), 0.0))
        r_pts = [
            Vector((0, 0, 0.42)) + dir_v * (r_base * 0.4),
            Vector((0, 0, 0.14)) + dir_v * (r_base * 1.9),
            Vector((0, 0, -0.06)) + dir_v * (r_base * 3.4),
        ]
        build_tapered_limb(bm, r_pts, [r_base * 0.52, r_base * 0.28, 0.04], sides=5)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    # Box-UV unwrap woody trunk
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=1.4)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)
    return obj


def seed_offset(rng: random.Random) -> float:
    return rng.uniform(0.0, 3.0)


def add_bough_card_cluster(
    bm: bmesh.types.BMesh,
    uv_layer,
    origin: Vector,
    direction: Vector,
    length: float,
    width: float,
    droop: float = 0.25,
) -> None:
    """Create 2 intersecting pitched/bent alpha-cutout branch cards with exact 0..1 UVs."""
    fwd = direction.normalized()
    up_ref = Vector((0, 0, 1)) if abs(fwd.z) < 0.92 else Vector((1, 0, 0))
    right = fwd.cross(up_ref).normalized()
    up = right.cross(fwd).normalized()

    p_mid = origin + fwd * (length * 0.5) - Vector((0, 0, droop * 0.35))
    p_tip = origin + fwd * length - Vector((0, 0, droop))

    # Card A (slightly pitched horizontal spray) + Card B (tilted 55 deg for 3D volume from all angles)
    for tilt_rad in (0.18, 1.05):
        axis_w = (right * math.cos(tilt_rad) + up * math.sin(tilt_rad)) * (width * 0.5)
        v0 = bm.verts.new(origin - axis_w * 0.75)
        v1 = bm.verts.new(origin + axis_w * 0.75)
        v2 = bm.verts.new(p_mid + axis_w)
        v3 = bm.verts.new(p_mid - axis_w)
        v4 = bm.verts.new(p_tip + axis_w * 0.65)
        v5 = bm.verts.new(p_tip - axis_w * 0.65)

        f1 = bm.faces.new((v0, v1, v2, v3))
        f2 = bm.faces.new((v3, v2, v4, v5))
        uvs1 = [(0.0, 0.0), (1.0, 0.0), (1.0, 0.55), (0.0, 0.55)]
        uvs2 = [(0.0, 0.55), (1.0, 0.55), (1.0, 1.0), (0.0, 1.0)]
        for loop, uv in zip(f1.loops, uvs1):
            loop[uv_layer].uv = uv
        for loop, uv in zip(f2.loops, uvs2):
            loop[uv_layer].uv = uv


def export_glb(filename: str) -> None:
    out_path = str(MODEL_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Blender -> {filename}")


def build_conifer(filename: str, seed: int, height: float, r_base: float, lean: Vector, tiers: int, bough_len: float, tint=(0.95, 1.0, 0.92)) -> None:
    reset_scene()
    rng = random.Random(seed)
    bark = make_opaque_mat("PineBark", "bark_pine.png", roughness=0.94)
    foliage = make_cutout_mat("PineBoughs", "bough_pine.png", tint=tint)

    add_roots_and_trunk("Trunk", height, r_base, 0.04, lean, bark, rng, root_count=4)

    # Woody lower branches + bough spray mesh
    f_mesh = bpy.data.meshes.new("FoliageCards")
    f_obj = bpy.data.objects.new("FoliageCards", f_mesh)
    bpy.context.scene.collection.objects.link(f_obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Add a few dead lower stubs for realism
    limb_mesh = bpy.data.meshes.new("Branches")
    limb_obj = bpy.data.objects.new("Branches", limb_mesh)
    bpy.context.scene.collection.objects.link(limb_obj)
    l_bm = bmesh.new()
    for _ in range(3):
        zt = rng.uniform(0.18, 0.34)
        ang = rng.uniform(0, math.tau)
        p0 = Vector((0, 0, height * zt)) + lean * (zt * zt)
        p1 = p0 + Vector((math.cos(ang), math.sin(ang), -0.18)).normalized() * rng.uniform(0.7, 1.15)
        build_tapered_limb(l_bm, [p0, p1], [0.05, 0.015], sides=5)

    for ti in range(tiers):
        t = ti / max(1, tiers - 1)
        z = height * (0.28 + 0.68 * t)
        trunk_pt = Vector((0, 0, z)) + lean * (t * t)
        branches_in_tier = max(3, int(6 - t * 3))
        span = bough_len * (1.0 - t * 0.72)
        for bi in range(branches_in_tier):
            ang = (bi / branches_in_tier) * math.tau + ti * 0.85 + rng.uniform(-0.28, 0.28)
            pitch = -0.18 + t * 0.45 + rng.uniform(-0.1, 0.1)
            dir_v = Vector((math.cos(ang), math.sin(ang), pitch)).normalized()
            if ti < tiers - 2 and bi % 2 == 0:
                build_tapered_limb(l_bm, [trunk_pt, trunk_pt + dir_v * (span * 0.65)], [0.06 * (1 - t * 0.5), 0.02], sides=5)
            add_bough_card_cluster(bm, uv_layer, trunk_pt, dir_v, span * rng.uniform(0.88, 1.14), span * 0.92, droop=0.32 * (1.0 - t * 0.6))

    # Top leader tuft + sub-crown collar
    sub_top_pt = Vector((0, 0, height * 0.86)) + lean * 0.85
    for a_sub in (0.4, 2.5, 4.6):
        add_bough_card_cluster(bm, uv_layer, sub_top_pt, Vector((math.cos(a_sub), math.sin(a_sub), 0.35)).normalized(), bough_len * 0.42, bough_len * 0.45, droop=0.08)
    top_pt = Vector((0, 0, height - 0.25)) + lean
    add_bough_card_cluster(bm, uv_layer, top_pt, Vector((0.05, 0.02, 1.0)), 1.15, 0.92, droop=0.05)

    l_bm.to_mesh(limb_mesh)
    l_bm.free()
    limb_obj.data.materials.append(bark)

    bm.to_mesh(f_mesh)
    bm.free()
    f_obj.data.materials.append(foliage)
    export_glb(filename)


def build_broadleaf(filename: str, seed: int, height: float, split_trunk: bool = False, tint=(0.92, 0.98, 0.88)) -> None:
    reset_scene()
    rng = random.Random(seed)
    bark = make_opaque_mat("HardwoodBark", "bark_hardwood.png", roughness=0.94)
    foliage = make_cutout_mat("BroadleafBoughs", "bough_broadleaf.png", tint=tint)

    lean = Vector((rng.uniform(-0.4, 0.4), rng.uniform(-0.3, 0.3), 0.0))
    add_roots_and_trunk("Trunk", height * 0.58, 0.32, 0.16, lean, bark, rng, root_count=5)

    l_mesh = bpy.data.meshes.new("Limbs")
    l_obj = bpy.data.objects.new("Limbs", l_mesh)
    bpy.context.scene.collection.objects.link(l_obj)
    l_bm = bmesh.new()

    f_mesh = bpy.data.meshes.new("Leaves")
    f_obj = bpy.data.objects.new("Leaves", f_mesh)
    bpy.context.scene.collection.objects.link(f_obj)
    f_bm = bmesh.new()
    uv_layer = f_bm.loops.layers.uv.new("UVMap")

    crown_base = Vector((0, 0, height * 0.52)) + lean * 0.3
    limb_count = 5 if not split_trunk else 6
    for i in range(limb_count):
        ang = (i / limb_count) * math.tau + rng.uniform(-0.25, 0.25)
        spread = rng.uniform(1.6, 2.5) if not split_trunk else rng.uniform(1.1, 1.8)
        rise = rng.uniform(1.8, 2.9)
        p_mid = crown_base + Vector((math.cos(ang) * spread * 0.5, math.sin(ang) * spread * 0.5, rise * 0.55))
        p_end = crown_base + Vector((math.cos(ang) * spread, math.sin(ang) * spread, rise))
        build_tapered_limb(l_bm, [crown_base, p_mid, p_end], [0.14, 0.09, 0.04], sides=6)

        # Attach 3 overlapping broadleaf sprays per main limb
        for sub in range(3):
            s_ang = ang + (sub - 1) * 0.85
            s_dir = Vector((math.cos(s_ang), math.sin(s_ang), rng.uniform(0.15, 0.65))).normalized()
            orig = p_mid if sub == 0 else p_end - s_dir * 0.3
            add_bough_card_cluster(f_bm, uv_layer, orig, s_dir, rng.uniform(1.7, 2.3), rng.uniform(1.6, 2.2), droop=0.18)

    # Central crown dome clusters filling the fork center
    for c_ang in (0.2, 2.3, 4.4):
        c_dir = Vector((math.cos(c_ang) * 0.45, math.sin(c_ang) * 0.45, 0.9)).normalized()
        add_bough_card_cluster(f_bm, uv_layer, crown_base + Vector((0, 0, 1.35)), c_dir, 2.0, 2.0, droop=0.14)

    l_bm.to_mesh(l_mesh)
    l_bm.free()
    l_obj.data.materials.append(bark)

    bpy.context.view_layer.objects.active = l_obj
    l_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=1.4)
    bpy.ops.object.mode_set(mode="OBJECT")
    l_obj.select_set(False)

    f_bm.to_mesh(f_mesh)
    f_bm.free()
    f_obj.data.materials.append(foliage)
    export_glb(filename)


def build_dead_snag() -> None:
    reset_scene()
    rng = random.Random(606)
    bark = make_opaque_mat("SnagBark", "bark_hardwood.png", roughness=0.95)
    add_roots_and_trunk("SnagTrunk", 5.6, 0.28, 0.07, Vector((0.42, -0.22, 0.0)), bark, rng, root_count=4)
    l_mesh = bpy.data.meshes.new("SnagLimbs")
    l_obj = bpy.data.objects.new("SnagLimbs", l_mesh)
    bpy.context.scene.collection.objects.link(l_obj)
    bm = bmesh.new()
    for p0, p1 in [
        (Vector((0.08, -0.04, 2.2)), Vector((1.2, 0.4, 3.0))),
        (Vector((0.15, -0.08, 3.1)), Vector((-1.1, -0.5, 3.9))),
        (Vector((0.28, -0.14, 4.2)), Vector((0.8, -0.9, 5.0))),
    ]:
        build_tapered_limb(bm, [p0, (p0 + p1) * 0.5 + Vector((0, 0, 0.15)), p1], [0.09, 0.05, 0.015], sides=5)
    bm.to_mesh(l_mesh)
    bm.free()
    l_obj.data.materials.append(bark)
    export_glb("tree_dead_snag.glb")


def build_flora_and_debris() -> None:
    # 1. Arching fern clump
    reset_scene()
    f_mat = make_cutout_mat("FernMat", "fern_frond.png", tint=(0.95, 1.0, 0.90))
    mesh = bpy.data.meshes.new("Ferns")
    obj = bpy.data.objects.new("Ferns", mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for i in range(6):
        ang = (i / 6.0) * math.tau + 0.2
        dir_v = Vector((math.cos(ang), math.sin(ang), 0.58)).normalized()
        add_bough_card_cluster(bm, uv_layer, Vector((0, 0, 0.02)), dir_v, 0.95, 0.62, droop=0.34)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(f_mat)
    export_glb("fern_clump.glb")

    # 2. Wild shrub bush
    reset_scene()
    b_mat = make_cutout_mat("BushMat", "bough_broadleaf.png", tint=(0.86, 0.95, 0.80))
    mesh2 = bpy.data.meshes.new("Shrub")
    obj2 = bpy.data.objects.new("Shrub", mesh2)
    bpy.context.scene.collection.objects.link(obj2)
    bm2 = bmesh.new()
    uv2 = bm2.loops.layers.uv.new("UVMap")
    rng = random.Random(712)
    for i in range(7):
        ang = (i / 7.0) * math.tau + rng.uniform(-0.2, 0.2)
        dir_v = Vector((math.cos(ang), math.sin(ang), rng.uniform(0.35, 0.85))).normalized()
        add_bough_card_cluster(bm2, uv2, Vector((0, 0, 0.05)), dir_v, rng.uniform(0.9, 1.3), rng.uniform(0.85, 1.2), droop=0.2)
    bm2.to_mesh(mesh2)
    bm2.free()
    obj2.data.materials.append(b_mat)
    export_glb("shrub_bush.glb")

    # 3. Forest mushrooms cluster on bark
    reset_scene()
    cap_mat = make_opaque_mat("MushCap", "emissive_amber.png", roughness=0.7)
    stem_mat = make_opaque_mat("MushStem", "stone_path.png", roughness=0.85)
    for idx, (mx, my, h, r) in enumerate([(0, 0, 0.22, 0.12), (0.14, 0.08, 0.16, 0.09), (-0.11, 0.10, 0.13, 0.07)]):
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=r * 0.28, depth=h, location=(mx, my, h * 0.5))
        st = bpy.context.active_object
        st.data.materials.append(stem_mat)
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=r, radius2=r * 0.25, depth=r * 0.65, location=(mx, my, h))
        cp = bpy.context.active_object
        cp.data.materials.append(cap_mat)
    export_glb("mushroom_cluster.glb")

    # 4. Exposed root tangle
    reset_scene()
    bark = make_opaque_mat("RootBark", "bark_hardwood.png", roughness=0.94)
    rm = bpy.data.meshes.new("Roots")
    ro = bpy.data.objects.new("Roots", rm)
    bpy.context.scene.collection.objects.link(ro)
    bmr = bmesh.new()
    for i in range(4):
        ang = i * 1.55
        d = Vector((math.cos(ang), math.sin(ang), 0))
        build_tapered_limb(bmr, [Vector((0, 0, 0.28)), d * 0.9 + Vector((0, 0, 0.24)), d * 1.8 + Vector((0, 0, -0.05))], [0.16, 0.10, 0.03], sides=5)
    bmr.to_mesh(rm)
    bmr.free()
    ro.data.materials.append(bark)
    export_glb("exposed_roots.glb")

    # 5. Fallen mossy log
    reset_scene()
    bark_p = make_opaque_mat("LogBark", "bark_pine.png", roughness=0.94)
    moss_m = make_opaque_mat("LogMoss", "moss_ground.png", roughness=0.92)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.27, depth=4.6, location=(0, 0, 0.22), rotation=(0, math.radians(88), 0.1))
    bpy.context.active_object.data.materials.append(bark_p)
    for px in (-1.2, 0.3, 1.4):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.35, location=(px, 0.0, 0.42))
        m_obj = bpy.context.active_object
        m_obj.scale = (1.6, 0.7, 0.32)
        bpy.ops.object.transform_apply(scale=True)
        m_obj.data.materials.append(moss_m)
    export_glb("fallen_log.glb")


def build_rocks() -> None:
    specs = [
        ("boulder_moss_a.glb", 501, "moss_ground.png", [((0, 0, 0.55), (1.35, 1.15, 0.88)), ((0.95, 0.35, 0.35), (0.8, 0.7, 0.55))]),
        ("boulder_moss_b.glb", 502, "cliff_rock.png", [((0, 0, 0.7), (1.65, 1.05, 1.15)), ((-1.0, -0.4, 0.4), (0.9, 0.9, 0.65))]),
        ("cliff_outcrop.glb", 503, "cliff_rock.png", [((0, 0, 2.3), (3.9, 2.5, 3.6)), ((-2.5, 0.5, 1.5), (2.4, 2.0, 2.3)), ((2.5, -0.4, 1.6), (2.6, 2.1, 2.6))]),
    ]
    for fname, seed, tex, parts in specs:
        reset_scene()
        rng = random.Random(seed)
        mat = make_opaque_mat("RockMat", tex, roughness=0.92)
        for i, (loc, sc) in enumerate(parts):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.9, location=loc)
            obj = bpy.context.active_object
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
            obj.data.materials.append(mat)
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.cube_project(cube_size=1.8)
            bpy.ops.object.mode_set(mode="OBJECT")
            obj.select_set(False)
        export_glb(fname)


if __name__ == "__main__":
    # 6 distinct tree models
    build_conifer("tree_spruce_mature.glb", 101, height=8.8, r_base=0.32, lean=Vector((0.25, 0.12, 0)), tiers=7, bough_len=2.6, tint=(0.90, 0.98, 0.88))
    build_conifer("tree_pine_leaning.glb", 102, height=7.4, r_base=0.26, lean=Vector((-0.95, 0.35, 0)), tiers=5, bough_len=2.3, tint=(0.86, 0.94, 0.84))
    build_conifer("tree_pine_young.glb", 103, height=4.4, r_base=0.14, lean=Vector((0.18, -0.15, 0)), tiers=4, bough_len=1.55, tint=(1.0, 1.04, 0.92))
    build_broadleaf("tree_oak_ancient.glb", 201, height=7.6, split_trunk=False, tint=(0.88, 0.96, 0.82))
    build_broadleaf("tree_birch_split.glb", 202, height=6.4, split_trunk=True, tint=(0.96, 1.0, 0.84))
    build_dead_snag()

    build_flora_and_debris()
    build_rocks()
