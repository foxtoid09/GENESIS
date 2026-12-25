"""Blender 5.3.0 headless script to author Batch B Quality Benchmark .glb assets:
1) weapon_service_pistol.glb (Sculta CAD + 1024px PBR textures + rigged slide/trigger/mag animations)
2) fp_rig_arms.glb (Anatomical exploration suit arms & 10-finger gloved hands + pistol animations)
3) npc_lyra_legacy.glb (Lyra stylized PS2 humanoid + Sculta props + 1024px PBR textures + humanoid animations)
"""
import math
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

ROOT = Path(__file__).resolve().parent.parent
CAD_DIR = ROOT / "tools" / "sculta" / "out"
TEX_DIR = ROOT / "assets" / "textures" / "benchmark"
MODEL_DIR = ROOT / "assets" / "models"
MODEL_DIR.mkdir(parents=True, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name: str, prefix: str, has_emissive: bool = True, emission_strength: float = 0.85) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def load_tex(suffix: str, non_color: bool = False):
        p = TEX_DIR / f"{prefix}_{suffix}.png"
        if not p.exists():
            return None
        img = bpy.data.images.load(str(p), check_existing=True)
        if non_color:
            img.colorspace_settings.name = "Non-Color"
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.interpolation = "Linear"
        return tn

    t_alb = load_tex("albedo", False)
    if t_alb:
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_orm = load_tex("orm", True)
    if t_orm:
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    t_nrm = load_tex("normal", True)
    if t_nrm:
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.85
        nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if has_emissive:
        t_ems = load_tex("emissive", False)
        if t_ems:
            nt.links.new(t_ems.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def px_rect_to_uv(x0: float, y0: float, x1: float, y1: float, size: float = 1024.0) -> tuple[float, float, float, float]:
    """Convert top-left pixel box (x0,y0..x1,y1) into GLTF/Blender bottom-left UV rect (u0,v0..u1,v1)."""
    return (x0 / size, 1.0 - y1 / size, x1 / size, 1.0 - y0 / size)


def project_faces_box_to_rect(
    bm: bmesh.types.BMesh,
    faces: list,
    uv_layer,
    uv_rect: tuple[float, float, float, float],
    bounds_min: Vector | None = None,
    bounds_max: Vector | None = None,
) -> None:
    """Clean triplanar-like box UV projection per face mapped strictly inside uv_rect (no distortion)."""
    u0, v0, u1, v1 = uv_rect
    pad_u = (u1 - u0) * 0.04
    pad_v = (v1 - v0) * 0.04
    iu0, iv0, iu1, iv1 = u0 + pad_u, v0 + pad_v, u1 - pad_u, v1 - pad_v

    verts = {v for f in faces for v in f.verts}
    if not verts:
        return
    if bounds_min is None or bounds_max is None:
        xs = [v.co.x for v in verts]
        ys = [v.co.y for v in verts]
        zs = [v.co.z for v in verts]
        bmin = Vector((min(xs), min(ys), min(zs)))
        bmax = Vector((max(xs), max(ys), max(zs)))
    else:
        bmin, bmax = bounds_min, bounds_max
    span = Vector((max(1e-4, bmax.x - bmin.x), max(1e-4, bmax.y - bmin.y), max(1e-4, bmax.z - bmin.z)))

    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if ax >= ay and ax >= az:
                pu = (co.y - bmin.y) / span.y
                pv = (co.z - bmin.z) / span.z
            elif ay >= ax and ay >= az:
                pu = (co.x - bmin.x) / span.x
                pv = (co.z - bmin.z) / span.z
            else:
                pu = (co.x - bmin.x) / span.x
                pv = (co.y - bmin.y) / span.y
            u = iu0 + max(0.0, min(1.0, pu)) * (iu1 - iu0)
            v = iv0 + max(0.0, min(1.0, pv)) * (iv1 - iv0)
            loop[uv_layer].uv = (u, v)


def set_faces_solid_uv(faces: list, uv_layer, u: float, v: float) -> None:
    for f in faces:
        for loop in f.loops:
            loop[uv_layer].uv = (u, v)


def build_loft_part(
    bm: bmesh.types.BMesh,
    rings_pts: list[list[Vector]],
    cap_start: bool = True,
    cap_end: bool = True,
    mat_idx: int = 0,
) -> list:
    """Create a closed or open lofted bmesh tube across ordered vertex rings; returns created faces."""
    v_rings = [[bm.verts.new(p) for p in ring] for ring in rings_pts]
    created_faces = []
    n_seg = len(v_rings[0])
    for r in range(len(v_rings) - 1):
        r0 = v_rings[r]
        r1 = v_rings[r + 1]
        for s in range(n_seg):
            s_next = (s + 1) % n_seg
            try:
                f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
                f.material_index = mat_idx
                f.smooth = True
                created_faces.append(f)
            except ValueError:
                pass
    if cap_start and len(v_rings[0]) >= 3:
        try:
            f = bm.faces.new(list(reversed(v_rings[0])))
            f.material_index = mat_idx
            created_faces.append(f)
        except ValueError:
            pass
    if cap_end and len(v_rings[-1]) >= 3:
        try:
            f = bm.faces.new(v_rings[-1])
            f.material_index = mat_idx
            created_faces.append(f)
        except ValueError:
            pass
    return created_faces


def ellipse_ring(
    center: Vector,
    rx: float,
    ry: float,
    segs: int = 10,
    axis: Vector = Vector((0, 0, 1)),
    front_ref: Vector = Vector((0, 1, 0)),
) -> list[Vector]:
    """Construct an elliptical cross-section ring orthogonal to `axis`."""
    ax = axis.normalized()
    right = front_ref.cross(ax)
    if right.length < 1e-4:
        right = Vector((1, 0, 0)).cross(ax)
    right.normalize()
    fwd = ax.cross(right).normalized()
    pts = []
    for i in range(segs):
        a = (i / segs) * math.tau
        pts.append(center + right * (math.cos(a) * rx) + fwd * (math.sin(a) * ry))
    return pts


def ensure_bone_weights(obj: bpy.types.Object, arm_obj: bpy.types.Object, rigid_map: dict[str, str] | None = None) -> None:
    """Create Armature modifier + bind weights (smooth envelope or clean bone regions)."""
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj


def add_pose_key(arm: bpy.types.Object, bone_name: str, frame: float, loc=None, rot_deg=None) -> None:
    pb = arm.pose.bones.get(bone_name)
    if not pb:
        return
    pb.rotation_mode = "XYZ"
    if loc is not None:
        pb.location = Vector(loc)
        pb.keyframe_insert(data_path="location", frame=frame)
    if rot_deg is not None:
        pb.rotation_euler = Euler((math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2])), "XYZ")
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def bake_action_to_nla(arm: bpy.types.Object, action_name: str, builder_fn) -> None:
    act = bpy.data.actions.new(name=action_name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
    builder_fn(arm)
    track = arm.animation_data.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(action_name, int(act.frame_range[0]), act)
    strip.name = action_name
    arm.animation_data.action = None


def export_glb(filepath: Path, objs: list[bpy.types.Object]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=str(filepath),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_apply=False,
        export_tangents=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"Exported -> {filepath.name}")


# ==============================================================================
# 1. GENESIS SERVICE PISTOL (weapon_service_pistol.glb)
# ==============================================================================
def generate_service_pistol() -> None:
    reset_scene()
    cad_path = CAD_DIR / "weapon_service_pistol_cad.glb"
    bpy.ops.import_scene.gltf(filepath=str(cad_path))

    # Map Sculta glTF imported mesh parts into one skinned mesh + Armature
    # Notice Blender glTF import rotates root to Y-up->Z-up automatically cleanly in local space!
    pistol_mat = make_pbr_mat("ServicePistolPBR", "pistol", has_emissive=True)

    part_bone = {
        "slide": "slide",
        "sights_tritium": "slide",
        "trigger": "trigger",
        "hammer": "hammer",
        "magazine": "magazine",
        "frame": "pistol_root",
        "barrel": "pistol_root",
        "grip_panels": "pistol_root",
    }
    part_uv_rect = {
        "slide": px_rect_to_uv(20, 20, 1004, 320),
        "sights_tritium": px_rect_to_uv(820, 360, 990, 490),
        "frame": px_rect_to_uv(20, 530, 600, 800),
        "grip_panels": px_rect_to_uv(635, 535, 1005, 805),
        "barrel": px_rect_to_uv(20, 835, 520, 1005),
        "trigger": px_rect_to_uv(20, 835, 520, 1005),
        "hammer": px_rect_to_uv(20, 835, 520, 1005),
        "magazine": px_rect_to_uv(555, 835, 1005, 1005),
    }

    combined_bm = bmesh.new()
    uv_layer = combined_bm.loops.layers.uv.new("UVMap")
    vgroup_faces: dict[str, list] = {b: [] for b in set(part_bone.values())}

    bpy.ops.object.select_all(action="DESELECT")
    imported_meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in imported_meshes:
        # Apply parent/world transform so coordinates are cleanly Z-up, +Y forward in meters
        m_world = obj.matrix_world.copy()
        name_key = obj.name.lower().split(".")[0]
        bone_name = "pistol_root"
        uv_rect = px_rect_to_uv(20, 530, 600, 800)
        for k, b in part_bone.items():
            if k in name_key:
                bone_name = b
                uv_rect = part_uv_rect[k]
                break

        temp_bm = bmesh.new()
        temp_bm.from_mesh(obj.data)
        bmesh.ops.transform(temp_bm, matrix=m_world, verts=temp_bm.verts)
        temp_bm.normal_update()

        v_map = {}
        for v in temp_bm.verts:
            v_map[v] = combined_bm.verts.new(v.co)
        new_faces = []
        for f in temp_bm.faces:
            try:
                nf = combined_bm.faces.new([v_map[v] for v in f.verts])
                nf.smooth = True
                new_faces.append(nf)
            except ValueError:
                pass
        temp_bm.free()

        combined_bm.normal_update()
        # Separate top-facing & endcap slide faces cleanly so stenciled side logo stays only on slide sides!
        if bone_name == "slide":
            top_fs = [f for f in new_faces if f.normal.z > 0.65]
            end_fs = [f for f in new_faces if f.normal.z <= 0.65 and abs(f.normal.y) > 0.72]
            side_fs = [f for f in new_faces if f.normal.z <= 0.65 and abs(f.normal.y) <= 0.72]
            project_faces_box_to_rect(combined_bm, side_fs, uv_layer, uv_rect)
            project_faces_box_to_rect(combined_bm, top_fs, uv_layer, px_rect_to_uv(20, 350, 740, 505))
            project_faces_box_to_rect(combined_bm, end_fs, uv_layer, px_rect_to_uv(25, 25, 190, 120))
        else:
            project_faces_box_to_rect(combined_bm, new_faces, uv_layer, uv_rect)
        vgroup_faces[bone_name].extend(new_faces)

    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)

    bmesh.ops.triangulate(combined_bm, faces=combined_bm.faces[:])
    bmesh.ops.recalc_face_normals(combined_bm, faces=combined_bm.faces)
    combined_bm.verts.ensure_lookup_table()
    combined_bm.verts.index_update()
    mesh = bpy.data.meshes.new("ServicePistolMesh")
    combined_bm.to_mesh(mesh)
    mesh.materials.append(pistol_mat)

    pistol_obj = bpy.data.objects.new("ServicePistol", mesh)
    bpy.context.scene.collection.objects.link(pistol_obj)

    # Create Vertex Groups per bone before freeing bmesh
    vert_to_bone = {}
    for bname, flist in vgroup_faces.items():
        for f in flist:
            if f.is_valid:
                for v in f.verts:
                    vert_to_bone[v.index] = bname
    combined_bm.free()

    for bname in ("pistol_root", "slide", "trigger", "hammer", "magazine"):
        pistol_obj.vertex_groups.new(name=bname)
    for v_idx, bname in vert_to_bone.items():
        pistol_obj.vertex_groups[bname].add([v_idx], 1.0, "REPLACE")

    # Sharp edge look via Edge Split modifier at 40 deg so machined serrations & bevels pop crisply
    es = pistol_obj.modifiers.new(name="EdgeSplit", type="EDGE_SPLIT")
    es.split_angle = math.radians(40.0)

    # Build Pistol Armature
    arm_data = bpy.data.armatures.new("PistolArmature")
    arm_obj = bpy.data.objects.new("PistolArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    def mk_bone(bname, head, tail, parent=None):
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if parent:
            eb.parent = arm_data.edit_bones[parent]
        return eb

    mk_bone("pistol_root", (0, 0, 0), (0, 0.08, 0))
    mk_bone("slide", (0, 0.01, 0.072), (0, 0.09, 0.072), "pistol_root")
    mk_bone("trigger", (0, -0.001, 0.036), (0, -0.001, 0.016), "pistol_root")
    mk_bone("hammer", (0, -0.091, 0.052), (0, -0.098, 0.068), "pistol_root")
    mk_bone("magazine", (0, -0.052, -0.014), (0, -0.068, -0.070), "pistol_root")
    bpy.ops.object.mode_set(mode="OBJECT")

    pistol_obj.parent = arm_obj
    ensure_bone_weights(pistol_obj, arm_obj)

    # Bake 3 pistol mechanical animations cleanly
    def anim_idle(arm):
        add_pose_key(arm, "slide", 0, (0, 0, 0))
        add_pose_key(arm, "slide", 24, (0, 0, 0))

    def anim_fire(arm):
        # 60 FPS * 0.24s = ~15 frames
        add_pose_key(arm, "slide", 0, (0, 0, 0))
        add_pose_key(arm, "trigger", 0, None, (0, 0, 0))
        add_pose_key(arm, "hammer", 0, None, (0, 0, 0))
        add_pose_key(arm, "trigger", 2, None, (18, 0, 0))
        add_pose_key(arm, "slide", 3, (0, -0.032, 0))
        add_pose_key(arm, "hammer", 3, None, (-22, 0, 0))
        add_pose_key(arm, "slide", 8, (0, 0.0, 0))
        add_pose_key(arm, "trigger", 9, None, (0, 0, 0))
        add_pose_key(arm, "hammer", 10, None, (0, 0, 0))

    def anim_reload(arm):
        # 1.15s @ 30fps = 35 frames
        add_pose_key(arm, "magazine", 0, (0, 0, 0))
        add_pose_key(arm, "slide", 0, (0, 0, 0))
        add_pose_key(arm, "magazine", 8, (0, -0.035, -0.14))
        add_pose_key(arm, "magazine", 16, (0, -0.035, -0.14))
        add_pose_key(arm, "magazine", 24, (0, 0, 0))
        add_pose_key(arm, "slide", 25, (0, 0, 0))
        add_pose_key(arm, "slide", 29, (0, -0.030, 0))
        add_pose_key(arm, "slide", 34, (0, 0, 0))

    bpy.context.scene.render.fps = 30
    bake_action_to_nla(arm_obj, "idle", anim_idle)
    bake_action_to_nla(arm_obj, "fire", anim_fire)
    bake_action_to_nla(arm_obj, "reload", anim_reload)

    export_glb(MODEL_DIR / "weapon_service_pistol.glb", [arm_obj, pistol_obj])


# ==============================================================================
# 2. FIRST-PERSON ARMS & GLOVED HANDS (fp_rig_arms.glb)
# ==============================================================================
def build_finger_chain(
    bm: bmesh.types.BMesh,
    uv_layer,
    joints: list[Vector],
    radii: list[float],
    bone_names: list[str],
    vert_weights: dict,
    wrap_uv: tuple[float, float, float, float],
    tip_uv: tuple[float, float, float, float],
) -> None:
    """Create a 3-segment sculpted anatomical finger with knuckle bulges and fingertip cap."""
    rings = []
    segs = 7
    for idx in range(len(joints)):
        pt = joints[idx]
        if idx < len(joints) - 1:
            ax = joints[idx + 1] - pt
        else:
            ax = pt - joints[idx - 1]
        r = radii[idx]
        rings.append(ellipse_ring(pt, r * 1.05, r * 0.88, segs=segs, axis=ax, front_ref=Vector((0, 0, 1))))

    v_rings = [[bm.verts.new(p) for p in ring] for ring in rings]
    # Assign weights cleanly per ring along joints
    for r_idx, vr in enumerate(v_rings):
        b_a = bone_names[min(r_idx, len(bone_names) - 1)]
        for v in vr:
            vert_weights[v] = [(b_a, 1.0)]

    faces_wrap = []
    faces_tip = []
    for r in range(len(v_rings) - 1):
        r0 = v_rings[r]
        r1 = v_rings[r + 1]
        is_tip_seg = (r >= len(v_rings) - 2)
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.smooth = True
            (faces_tip if is_tip_seg else faces_wrap).append(f)

    # Cap base & rounded tip
    try:
        fb = bm.faces.new(list(reversed(v_rings[0])))
        faces_wrap.append(fb)
    except ValueError:
        pass
    tip_center = joints[-1] + (joints[-1] - joints[-2]).normalized() * (radii[-1] * 0.65)
    vt = bm.verts.new(tip_center)
    vert_weights[vt] = [(bone_names[-1], 1.0)]
    for s in range(segs):
        sn = (s + 1) % segs
        ft = bm.faces.new((v_rings[-1][s], v_rings[-1][sn], vt))
        ft.smooth = True
        faces_tip.append(ft)

    bm.normal_update()
    project_faces_box_to_rect(bm, faces_wrap, uv_layer, wrap_uv)
    project_faces_box_to_rect(bm, faces_tip, uv_layer, tip_uv)


def generate_fp_arms() -> None:
    reset_scene()
    arms_mat = make_pbr_mat("FPArmsPBR", "fp_arms", has_emissive=True)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vert_weights: dict = {}

    uv_sleeve = px_rect_to_uv(20, 20, 660, 360)
    uv_telemetry = px_rect_to_uv(695, 115, 905, 245)
    uv_leather = px_rect_to_uv(20, 395, 600, 725)
    uv_knuckle = px_rect_to_uv(635, 395, 1005, 725)
    uv_fwrap = px_rect_to_uv(20, 755, 620, 1005)
    uv_ftip = px_rect_to_uv(655, 755, 1005, 1005)

    # Positioned +0.398m forward so brown grip settles cleanly inside wrapped right & support fingers!
    p_sock = Vector((0.155, 0.398, -0.155))

    # Build sculpted forearm -> cuff -> palm helper
    def build_arm_limb(side: str, pts: list[tuple[Vector, float, float, str]]) -> None:
        v_rings = []
        ring_bones = []
        segs = 10
        for idx, (pos, rx, ry, bname) in enumerate(pts):
            ax = (pts[idx + 1][0] - pos) if idx < len(pts) - 1 else (pos - pts[idx - 1][0])
            ring = ellipse_ring(pos, rx, ry, segs=segs, axis=ax, front_ref=Vector((0, 0, 1)))
            vring = [bm.verts.new(p) for p in ring]
            for v in vring:
                vert_weights[v] = [(bname, 1.0)]
            v_rings.append(vring)
            ring_bones.append(bname)

        sleeve_fs, cuff_fs, palm_fs = [], [], []
        for r in range(len(v_rings) - 1):
            r0, r1 = v_rings[r], v_rings[r + 1]
            target_list = sleeve_fs if r < 3 else (cuff_fs if r == 3 else palm_fs)
            for s in range(segs):
                sn = (s + 1) % segs
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.smooth = True
                target_list.append(f)
        try:
            palm_fs.append(bm.faces.new(v_rings[-1]))
        except ValueError:
            pass
        try:
            sleeve_fs.append(bm.faces.new(list(reversed(v_rings[0]))))
        except ValueError:
            pass

        bm.normal_update()
        project_faces_box_to_rect(bm, sleeve_fs, uv_layer, uv_sleeve)
        project_faces_box_to_rect(bm, cuff_fs, uv_layer, uv_leather)
        project_faces_box_to_rect(bm, palm_fs, uv_layer, uv_leather)

        # Armored knuckle plate bridge across back of hand (last ring - 1)
        kn_center = pts[-1][0] + Vector((0.008 if side == "R" else -0.008, 0.006, 0.022))
        kn_bm = bmesh.new()
        bmesh.ops.create_cube(kn_bm, size=1.0)
        bmesh.ops.scale(kn_bm, vec=(0.018, 0.036, 0.046), verts=kn_bm.verts)
        bmesh.ops.bevel(kn_bm, geom=list(kn_bm.edges), offset=0.004, segments=1, affect="EDGES")
        m_kn = Matrix.Translation(kn_center) @ Euler((0.0, math.radians(-12 if side == "R" else 12), math.radians(10 if side == "R" else -10))).to_matrix().to_4x4()
        bmesh.ops.transform(kn_bm, matrix=m_kn, verts=kn_bm.verts)
        vmap = {kv: bm.verts.new(kv.co) for kv in kn_bm.verts}
        for nv in vmap.values():
            vert_weights[nv] = [(f"Wrist.{side}", 1.0)]
        kn_fs = []
        for kf in kn_bm.faces:
            nf = bm.faces.new([vmap[kv] for kv in kf.verts])
            nf.smooth = True
            kn_fs.append(nf)
        kn_bm.free()
        bm.normal_update()
        project_faces_box_to_rect(bm, kn_fs, uv_layer, uv_knuckle)

    # Right Arm (shooting hand wrapped snugly around pistol grip backstrap)
    build_arm_limb("R", [
        (Vector((0.340, 0.020, -0.340)), 0.056, 0.052, "Forearm.R"),
        (Vector((0.285, 0.115, -0.280)), 0.050, 0.046, "Forearm.R"),
        (Vector((0.228, 0.210, -0.220)), 0.043, 0.039, "Forearm.R"),
        (Vector((0.186, 0.268, -0.186)), 0.045, 0.040, "Wrist.R"),   # Armored strap cuff
        (Vector((0.172, 0.305, -0.158)), 0.034, 0.040, "Wrist.R"),   # Hand heel
        (Vector((0.166, 0.340, -0.145)), 0.025, 0.042, "Wrist.R"),   # Metacarpal knuckles
    ])

    # Left Support Arm + Wrist Telemetry Strip
    build_arm_limb("L", [
        (Vector((-0.260, 0.030, -0.350)), 0.056, 0.052, "Forearm.L"),
        (Vector((-0.130, 0.135, -0.295)), 0.048, 0.045, "Forearm.L"),
        (Vector((-0.015, 0.230, -0.240)), 0.041, 0.038, "Forearm.L"),
        (Vector((0.058, 0.282, -0.205)), 0.043, 0.039, "Wrist.L"),
        (Vector((0.105, 0.328, -0.182)), 0.032, 0.038, "Wrist.L"),
        (Vector((0.128, 0.358, -0.168)), 0.024, 0.039, "Wrist.L"),
    ])

    # Left forearm Genesis telemetry display pad
    pad_bm = bmesh.new()
    bmesh.ops.create_cube(pad_bm, size=1.0)
    bmesh.ops.scale(pad_bm, vec=(0.034, 0.068, 0.014), verts=pad_bm.verts)
    bmesh.ops.bevel(pad_bm, geom=list(pad_bm.edges), offset=0.002, segments=1, affect="EDGES")
    m_pad = Matrix.Translation(Vector((-0.025, 0.220, -0.205))) @ Euler((math.radians(24), math.radians(-10), math.radians(-38))).to_matrix().to_4x4()
    bmesh.ops.transform(pad_bm, matrix=m_pad, verts=pad_bm.verts)
    pmap = {pv: bm.verts.new(pv.co) for pv in pad_bm.verts}
    for nv in pmap.values():
        vert_weights[nv] = [("Forearm.L", 1.0)]
    pfs = []
    for pf in pad_bm.faces:
        nf = bm.faces.new([pmap[pv] for pv in pf.verts])
        nf.smooth = True
        pfs.append(nf)
    pad_bm.free()
    bm.normal_update()
    project_faces_box_to_rect(bm, pfs, uv_layer, uv_telemetry)

    # Right Hand 5 Articulated Fingers positioned around pistol grip (grip center ~ p_sock + (0, -0.052, -0.008))
    # Remember pistol local grip sits around y_grip = 0.318, z_grip = -0.148; trigger at (0.155, 0.369, -0.108)!
    build_finger_chain(bm, uv_layer, [
        Vector((0.172, 0.338, -0.112)), Vector((0.174, 0.358, -0.108)), Vector((0.166, 0.369, -0.108)), Vector((0.156, 0.369, -0.108)),
    ], [0.0095, 0.0085, 0.0076, 0.0068], ["Index1.R", "Index2.R", "Index3.R"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.168, 0.342, -0.132)), Vector((0.164, 0.358, -0.136)), Vector((0.144, 0.355, -0.137)), Vector((0.133, 0.342, -0.136)),
    ], [0.0096, 0.0086, 0.0076, 0.0068], ["Middle1.R", "Middle2.R", "Middle3.R"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.166, 0.336, -0.152)), Vector((0.160, 0.351, -0.156)), Vector((0.140, 0.348, -0.157)), Vector((0.130, 0.335, -0.156)),
    ], [0.0090, 0.0080, 0.0072, 0.0064], ["Ring1.R", "Ring2.R", "Ring3.R"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.162, 0.328, -0.170)), Vector((0.155, 0.341, -0.173)), Vector((0.138, 0.338, -0.174)), Vector((0.129, 0.326, -0.173)),
    ], [0.0080, 0.0072, 0.0064, 0.0058], ["Pinky1.R", "Pinky2.R", "Pinky3.R"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.142, 0.312, -0.118)), Vector((0.132, 0.332, -0.104)), Vector((0.130, 0.352, -0.100)), Vector((0.133, 0.366, -0.098)),
    ], [0.0110, 0.0095, 0.0085, 0.0076], ["Thumb1.R", "Thumb2.R", "Thumb2.R"], vert_weights, uv_fwrap, uv_ftip)

    # Left Support Hand 5 Articulated Fingers cupping outside right fingers & under trigger guard
    build_finger_chain(bm, uv_layer, [
        Vector((0.124, 0.362, -0.145)), Vector((0.140, 0.376, -0.138)), Vector((0.162, 0.372, -0.138)), Vector((0.174, 0.360, -0.142)),
    ], [0.0095, 0.0085, 0.0076, 0.0068], ["Index1.L", "Index2.L", "Index3.L"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.122, 0.356, -0.162)), Vector((0.140, 0.369, -0.158)), Vector((0.166, 0.363, -0.157)), Vector((0.175, 0.348, -0.160)),
    ], [0.0096, 0.0086, 0.0076, 0.0068], ["Middle1.L", "Middle2.L", "Middle3.L"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.120, 0.348, -0.179)), Vector((0.138, 0.359, -0.176)), Vector((0.162, 0.353, -0.176)), Vector((0.170, 0.338, -0.178)),
    ], [0.0090, 0.0080, 0.0072, 0.0064], ["Ring1.L", "Ring2.L", "Ring3.L"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.118, 0.338, -0.194)), Vector((0.135, 0.348, -0.192)), Vector((0.156, 0.342, -0.192)), Vector((0.163, 0.329, -0.193)),
    ], [0.0080, 0.0072, 0.0064, 0.0058], ["Pinky1.L", "Pinky2.L", "Pinky3.L"], vert_weights, uv_fwrap, uv_ftip)

    build_finger_chain(bm, uv_layer, [
        Vector((0.122, 0.342, -0.132)), Vector((0.125, 0.368, -0.106)), Vector((0.128, 0.390, -0.098)), Vector((0.131, 0.408, -0.096)),
    ], [0.0110, 0.0095, 0.0085, 0.0076], ["Thumb1.L", "Thumb2.L", "Thumb2.L"], vert_weights, uv_fwrap, uv_ftip)

    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    mesh = bpy.data.meshes.new("FPArmsMesh")
    bm.to_mesh(mesh)
    mesh.materials.append(arms_mat)

    arms_obj = bpy.data.objects.new("FPArms", mesh)
    bpy.context.scene.collection.objects.link(arms_obj)

    all_bones = set()
    for wlist in vert_weights.values():
        for bn, _ in wlist:
            all_bones.add(bn)
    for bn in sorted(all_bones):
        arms_obj.vertex_groups.new(name=bn)
    for bmv, wlist in vert_weights.items():
        if bmv.is_valid:
            for bn, w in wlist:
                arms_obj.vertex_groups[bn].add([bmv.index], w, "REPLACE")
    bm.free()

    # Build Armature with WeaponSocket.R cleanly parented to Wrist.R
    arm_data = bpy.data.armatures.new("FPArmsArmature")
    arm_obj = bpy.data.objects.new("FPArmsArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    def eb_new(bn, h, t, parent=None):
        eb = arm_data.edit_bones.new(bn)
        eb.head = Vector(h)
        eb.tail = Vector(t)
        if parent:
            eb.parent = arm_data.edit_bones[parent]
        return eb

    eb_new("Root", (0, 0, -0.2), (0, 0.1, -0.2))
    eb_new("Forearm.R", (0.34, 0.02, -0.34), (0.186, 0.268, -0.186), "Root")
    eb_new("Wrist.R", (0.186, 0.268, -0.186), (0.166, 0.340, -0.145), "Forearm.R")
    eb_new("WeaponSocket.R", p_sock, p_sock + Vector((0, 0, 0.09)), "Wrist.R")

    eb_new("Forearm.L", (-0.26, 0.03, -0.35), (0.058, 0.282, -0.205), "Root")
    eb_new("Wrist.L", (0.058, 0.282, -0.205), (0.128, 0.358, -0.168), "Forearm.L")

    for bn in sorted(all_bones):
        if bn in ("Forearm.R", "Wrist.R", "Forearm.L", "Wrist.L"):
            continue
        side = ".R" if bn.endswith(".R") else ".L"
        eb_new(bn, (0.15 if side == ".R" else 0.12, 0.35, -0.14), (0.15 if side == ".R" else 0.12, 0.38, -0.14), f"Wrist{side}")

    bpy.ops.object.mode_set(mode="OBJECT")
    arms_obj.parent = arm_obj
    ensure_bone_weights(arms_obj, arm_obj)

    # Bake 7 synchronized First-Person Animations
    bpy.context.scene.render.fps = 30

    def p_idle(arm):
        add_pose_key(arm, "Root", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Root", 36, (0.003, 0.0, 0.006), (0.5, 0, 0))
        add_pose_key(arm, "Root", 72, (0, 0, 0), (0, 0, 0))

    def p_walk(arm):
        add_pose_key(arm, "Root", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Root", 6, (-0.008, 0, 0.008), (0.8, 0, 1.2))
        add_pose_key(arm, "Root", 12, (0, 0, -0.004), (0, 0, 0))
        add_pose_key(arm, "Root", 18, (0.008, 0, 0.008), (0.8, 0, -1.2))
        add_pose_key(arm, "Root", 24, (0, 0, 0), (0, 0, 0))

    def p_sprint(arm):
        add_pose_key(arm, "Root", 0, (-0.02, -0.02, -0.06), (-18, 8, 12))
        add_pose_key(arm, "Root", 8, (0.0, -0.01, -0.04), (-22, 4, 8))
        add_pose_key(arm, "Root", 16, (-0.02, -0.02, -0.06), (-18, 8, 12))

    def p_fire(arm):
        add_pose_key(arm, "Root", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Wrist.R", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Root", 2, (0, -0.036, 0.012), (4.5, 0, 0))
        add_pose_key(arm, "Wrist.R", 2, (0, 0, 0), (9.5, 0, 0))
        add_pose_key(arm, "Root", 8, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Wrist.R", 9, (0, 0, 0), (0, 0, 0))

    def p_reload(arm):
        add_pose_key(arm, "Forearm.R", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Forearm.L", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Forearm.R", 10, (-0.015, 0.02, -0.035), (8, -34, 18))
        add_pose_key(arm, "Forearm.L", 10, (-0.04, -0.04, -0.15), (-20, 0, 0))
        add_pose_key(arm, "Forearm.L", 22, (0.0, 0.02, -0.02), (4, 0, 0))
        add_pose_key(arm, "Forearm.R", 25, (-0.015, 0.02, -0.035), (6, -24, 14))
        add_pose_key(arm, "Forearm.R", 34, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Forearm.L", 34, (0, 0, 0), (0, 0, 0))

    def p_equip(arm):
        add_pose_key(arm, "Root", 0, (0, -0.04, -0.22), (-26, 0, 0))
        add_pose_key(arm, "Root", 10, (0, 0, 0.01), (2, 0, 0))
        add_pose_key(arm, "Root", 14, (0, 0, 0), (0, 0, 0))

    def p_inspect(arm):
        add_pose_key(arm, "Forearm.R", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Forearm.L", 0, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Forearm.R", 14, (-0.06, 0.05, 0.04), (10, -48, 22))
        add_pose_key(arm, "Forearm.L", 14, (-0.06, -0.05, -0.10), (-18, 0, 0))
        add_pose_key(arm, "Forearm.R", 36, (-0.05, 0.05, 0.04), (8, 42, -16))
        add_pose_key(arm, "Forearm.R", 52, (0, 0, 0), (0, 0, 0))
        add_pose_key(arm, "Forearm.L", 52, (0, 0, 0), (0, 0, 0))

    bake_action_to_nla(arm_obj, "pistol_idle", p_idle)
    bake_action_to_nla(arm_obj, "pistol_walk", p_walk)
    bake_action_to_nla(arm_obj, "pistol_sprint", p_sprint)
    bake_action_to_nla(arm_obj, "pistol_fire", p_fire)
    bake_action_to_nla(arm_obj, "pistol_reload", p_reload)
    bake_action_to_nla(arm_obj, "pistol_equip", p_equip)
    bake_action_to_nla(arm_obj, "pistol_inspect", p_inspect)

    export_glb(MODEL_DIR / "fp_rig_arms.glb", [arm_obj, arms_obj])


# ==============================================================================
# 3. HAVEN NPC BENCHMARK: LYRA (npc_lyra_legacy.glb) — 1.68m Athletic Explorer
# ==============================================================================
def add_skinned_box(
    bm: bmesh.types.BMesh,
    uv_layer,
    center: Vector,
    size: Vector,
    rot_deg: tuple[float, float, float],
    bone_name: str,
    vert_weights: dict,
    uv_rect: tuple[float, float, float, float],
    bevel_amt: float = 0.004,
) -> list:
    tbm = bmesh.new()
    bmesh.ops.create_cube(tbm, size=1.0)
    bmesh.ops.scale(tbm, vec=size, verts=tbm.verts)
    if bevel_amt > 0:
        bmesh.ops.bevel(tbm, geom=list(tbm.edges), offset=bevel_amt, segments=1, affect="EDGES")
    m = Matrix.Translation(center) @ Euler((math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2])), "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(tbm, matrix=m, verts=tbm.verts)
    vmap = {tv: bm.verts.new(tv.co) for tv in tbm.verts}
    for nv in vmap.values():
        vert_weights[nv] = [(bone_name, 1.0)]
    new_fs = []
    for tf in tbm.faces:
        nf = bm.faces.new([vmap[tv] for tv in tf.verts])
        nf.smooth = True
        new_fs.append(nf)
    tbm.free()
    bm.normal_update()
    project_faces_box_to_rect(bm, new_fs, uv_layer, uv_rect)
    return new_fs


def generate_lyra() -> None:
    reset_scene()
    lyra_mat = make_pbr_mat("LyraPBR", "lyra", has_emissive=True, emission_strength=0.28)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vert_weights: dict = {}

    uv_skin_neck = px_rect_to_uv(530, 20, 750, 230)
    uv_hair = px_rect_to_uv(530, 275, 1005, 495)
    uv_jacket = px_rect_to_uv(20, 525, 495, 825)
    uv_trousers = px_rect_to_uv(530, 525, 765, 825)
    uv_strap = px_rect_to_uv(790, 525, 1005, 730)
    uv_teal_patch = px_rect_to_uv(790, 750, 870, 825)
    uv_pack = px_rect_to_uv(15, 855, 325, 1008)
    uv_boots = px_rect_to_uv(355, 855, 665, 1008)
    uv_goggles_metal = px_rect_to_uv(695, 855, 845, 1008)
    uv_goggles_glass = px_rect_to_uv(870, 855, 940, 1008)
    uv_scanner_led = px_rect_to_uv(958, 855, 1012, 1008)

    # Helper to loft anatomical body sections with clean loop-to-bone weighting
    def add_anatomic_loft(specs: list[tuple[Vector, float, float, str]], uv_rect: tuple[float, float, float, float], segs: int = 12, cap_end: bool = True) -> list:
        v_rings = []
        for idx, (pos, rx, ry, bn) in enumerate(specs):
            ax = (specs[idx + 1][0] - pos) if idx < len(specs) - 1 else (pos - specs[idx - 1][0])
            ring = ellipse_ring(pos, rx, ry, segs=segs, axis=ax, front_ref=Vector((0, 1, 0)))
            vr = [bm.verts.new(p) for p in ring]
            for v in vr:
                vert_weights[v] = [(bn, 1.0)]
            v_rings.append(vr)
        fs = []
        for r in range(len(v_rings) - 1):
            r0, r1 = v_rings[r], v_rings[r + 1]
            for s in range(segs):
                sn = (s + 1) % segs
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.smooth = True
                fs.append(f)
        if cap_end:
            try:
                fs.append(bm.faces.new(list(reversed(v_rings[0]))))
                fs.append(bm.faces.new(v_rings[-1]))
            except ValueError:
                pass
        bm.normal_update()
        project_faces_box_to_rect(bm, fs, uv_layer, uv_rect)
        return fs

    # --- A. TORSO, WAIST, PELVIS, RIBBED UNDERSHIRT & OPEN COLLARED OCHRE JACKET (1:7.7 Proportions) ---
    # Inner dark ribbed utility undershirt core (visible down front V-split)
    add_anatomic_loft([
        (Vector((0.0, 0.00, 0.88)), 0.145, 0.092, "Hips"),
        (Vector((0.0, 0.00, 1.03)), 0.124, 0.082, "Spine"),
        (Vector((0.0, 0.01, 1.19)), 0.150, 0.096, "Chest"),
        (Vector((0.0, 0.01, 1.33)), 0.162, 0.098, "Chest"),
        (Vector((0.0, 0.00, 1.40)), 0.096, 0.068, "Chest"),
    ], uv_strap, segs=12)

    # Sculpted Open Ochre Field Jacket shell (wraps sides/back and parts at front centerline into left & right lapels)
    jacket_rings = [
        # (z, y_off, rx, ry, bone)
        (0.84,  0.00, 0.166, 0.106, "Hips"),
        (0.94,  0.00, 0.156, 0.098, "Hips"),
        (1.04,  0.00, 0.138, 0.092, "Spine"),
        (1.19,  0.01, 0.166, 0.108, "Chest"),
        (1.33,  0.01, 0.180, 0.112, "Chest"),
        (1.40,  0.00, 0.126, 0.084, "Chest"),
    ]
    # Build C-section open front jacket arc from +25 deg (right lapel) around back to +335 deg (left lapel)
    j_segs = 13
    jv_rings = []
    for rz, ryo, rx, ry, bn in jacket_rings:
        vr = []
        for s in range(j_segs):
            # angle starts slightly past +Y (front) on left (-22 deg) around back (-180) to right (+22 deg)
            frac = s / float(j_segs - 1)
            ang = math.radians(-22.0 - frac * 316.0)
            vx = math.sin(ang) * rx
            vy = math.cos(ang) * ry + ryo
            v = bm.verts.new(Vector((vx, vy, rz)))
            vert_weights[v] = [(bn, 1.0)]
            vr.append(v)
        jv_rings.append(vr)
    j_fs = []
    for r in range(len(jv_rings) - 1):
        r0, r1 = jv_rings[r], jv_rings[r + 1]
        for s in range(j_segs - 1):
            f = bm.faces.new((r0[s], r0[s + 1], r1[s + 1], r1[s]))
            f.smooth = True
            j_fs.append(f)
    bm.normal_update()
    project_faces_box_to_rect(bm, j_fs, uv_layer, uv_jacket)

    # Folded notched jacket collar lapels + collar stand around neck
    add_skinned_box(bm, uv_layer, Vector((-0.056, 0.095, 1.34)), Vector((0.048, 0.022, 0.125)), (8, 0, 24), "Chest", vert_weights, uv_jacket, 0.004)
    add_skinned_box(bm, uv_layer, Vector(( 0.056, 0.095, 1.34)), Vector((0.048, 0.022, 0.125)), (8, 0, -24), "Chest", vert_weights, uv_jacket, 0.004)
    add_skinned_box(bm, uv_layer, Vector((0.0, -0.050, 1.41)), Vector((0.132, 0.058, 0.062)), (-16, 0, 0), "Chest", vert_weights, uv_jacket, 0.008)

    # Chest pockets & diagonal cross-chest harness strap + belt + utility pouches
    add_skinned_box(bm, uv_layer, Vector((-0.092, 0.104, 1.23)), Vector((0.064, 0.020, 0.076)), (-4, 0, 6), "Chest", vert_weights, uv_jacket, 0.004)
    add_skinned_box(bm, uv_layer, Vector(( 0.092, 0.104, 1.23)), Vector((0.064, 0.020, 0.076)), (-4, 0, -6), "Chest", vert_weights, uv_jacket, 0.004)
    add_skinned_box(bm, uv_layer, Vector((-0.084, 0.015, 1.24)), Vector((0.030, 0.218, 0.27)), (0, 0, 0), "Chest", vert_weights, uv_strap, 0.003)
    add_skinned_box(bm, uv_layer, Vector(( 0.084, 0.015, 1.24)), Vector((0.030, 0.218, 0.27)), (0, 0, 0), "Chest", vert_weights, uv_strap, 0.003)
    # Diagonal chest harness webbing strap holding chest beacon
    add_skinned_box(bm, uv_layer, Vector((0.0, 0.102, 1.19)), Vector((0.030, 0.016, 0.30)), (0, 42, 0), "Chest", vert_weights, uv_strap, 0.002)
    # Waist utility belt + pouches
    add_skinned_box(bm, uv_layer, Vector((0.0, 0.0, 0.96)), Vector((0.295, 0.190, 0.052)), (0, 0, 0), "Hips", vert_weights, uv_strap, 0.006)
    add_skinned_box(bm, uv_layer, Vector((0.150, 0.02, 0.94)), Vector((0.044, 0.084, 0.098)), (0, 0, 0), "Hips", vert_weights, uv_pack, 0.006)
    add_skinned_box(bm, uv_layer, Vector((-0.150, 0.01, 0.94)), Vector((0.044, 0.078, 0.090)), (0, 0, 0), "Hips", vert_weights, uv_pack, 0.006)

    # Compact Field Backpack + top rolled bedroll
    add_skinned_box(bm, uv_layer, Vector((0.0, -0.158, 1.21)), Vector((0.23, 0.125, 0.31)), (-4, 0, 0), "Chest", vert_weights, uv_pack, 0.016)
    add_skinned_box(bm, uv_layer, Vector((0.0, -0.168, 1.38)), Vector((0.25, 0.082, 0.082)), (0, 0, 0), "Chest", vert_weights, uv_boots, 0.016)

    # --- B. NECK & CHISELED PS2 HEAD + FACE (Sleek 1:7.7 head-to-body ratio, deep eye sockets & jawline) ---
    add_anatomic_loft([
        (Vector((0.0, -0.004, 1.38)), 0.048, 0.046, "Neck"),
        (Vector((0.0,  0.002, 1.44)), 0.042, 0.042, "Neck"),
        (Vector((0.0,  0.006, 1.48)), 0.044, 0.046, "Head"),
    ], uv_skin_neck, segs=10)

    h_rings = [
        (1.472,  0.020, 0.036, 0.046),  # Chiseled narrow chin
        (1.498,  0.020, 0.056, 0.068),  # Jawline / lips
        (1.528,  0.018, 0.068, 0.082),  # Cheekbones / nose tip
        (1.566,  0.012, 0.073, 0.088),  # Eye socket / brow ridge
        (1.608,  0.004, 0.074, 0.090),  # Forehead
        (1.648, -0.006, 0.062, 0.078),  # Crown
        (1.672, -0.010, 0.032, 0.042),  # Top skull
    ]
    head_segs = 16
    hv_rings = []
    for rz, ry_off, rx, ry in h_rings:
        vr = []
        for s in range(head_segs):
            ang = (s / head_segs) * math.tau
            sx = math.sin(ang)
            sy = math.cos(ang)
            vx = sx * rx
            vy = sy * ry + ry_off
            vz = rz
            if sy > 0.45:
                if abs(rz - 1.566) < 0.015:
                    if abs(sx) > 0.16 and abs(sx) < 0.62:
                        vy -= 0.015  # Deep PS2 eye socket shadow recess
                    elif abs(sx) <= 0.16:
                        vy += 0.013  # Brow glabella ridge
                elif abs(rz - 1.528) < 0.015:
                    if abs(sx) < 0.15:
                        vy += 0.021  # Defined nose bridge & tip
                    elif abs(sx) < 0.52:
                        vy += 0.008  # Cheekbone contour
                elif abs(rz - 1.498) < 0.015 and abs(sx) < 0.22:
                    vy += 0.009
                elif abs(rz - 1.472) < 0.015 and abs(sx) < 0.28:
                    vy += 0.011
            v = bm.verts.new(Vector((vx, vy, vz)))
            vert_weights[v] = [("Head", 1.0)]
            vr.append(v)
        hv_rings.append(vr)

    head_front_fs, head_back_fs = [], []
    for r in range(len(hv_rings) - 1):
        r0, r1 = hv_rings[r], hv_rings[r + 1]
        for s in range(head_segs):
            sn = (s + 1) % head_segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.smooth = True
            if f.calc_center_median().y > 0.024:
                head_front_fs.append(f)
            else:
                head_back_fs.append(f)
    try:
        head_back_fs.append(bm.faces.new(list(reversed(hv_rings[0]))))
        head_back_fs.append(bm.faces.new(hv_rings[-1]))
    except ValueError:
        pass

    bm.normal_update()
    fu0, fv0, fu1, fv1 = px_rect_to_uv(0, 0, 512, 512)
    for f in head_front_fs:
        for loop in f.loops:
            co = loop.vert.co
            ang_x = math.atan2(co.x, max(0.02, co.y))
            u_norm = clamp01(0.5 + ang_x / 1.38)
            v_norm = clamp01((co.z - 1.458) / 0.205)
            loop[uv_layer].uv = (fu0 + u_norm * (fu1 - fu0), fv0 + v_norm * (fv1 - fv0))
    project_faces_box_to_rect(bm, head_back_fs, uv_layer, uv_skin_neck)

    add_skinned_box(bm, uv_layer, Vector((-0.076, 0.002, 1.548)), Vector((0.014, 0.026, 0.044)), (0, -8, -10), "Head", vert_weights, uv_skin_neck, 0.004)
    add_skinned_box(bm, uv_layer, Vector(( 0.076, 0.002, 1.548)), Vector((0.014, 0.026, 0.044)), (0,  8,  10), "Head", vert_weights, uv_skin_neck, 0.004)

    # --- C. FEATHERED MESSY EXPLORER BOB HAIRSTYLE ---
    add_anatomic_loft([
        (Vector((0.0, -0.022, 1.550)), 0.080, 0.082, "Head"),
        (Vector((0.0, -0.016, 1.608)), 0.082, 0.090, "Head"),
        (Vector((0.0, -0.014, 1.652)), 0.072, 0.082, "Head"),
        (Vector((0.0, -0.015, 1.682)), 0.040, 0.048, "Head"),
    ], uv_hair, segs=14)
    add_anatomic_loft([
        (Vector((0.0, -0.058, 1.595)), 0.078, 0.042, "Head"),
        (Vector((0.0, -0.072, 1.520)), 0.072, 0.036, "Head"),
        (Vector((0.0, -0.062, 1.462)), 0.048, 0.020, "Head"),
    ], uv_hair, segs=10)
    # Tapered wispy cheek locks curving naturally
    for side_x in (-1.0, 1.0):
        add_anatomic_loft([
            (Vector((side_x * 0.066, 0.014, 1.610)), 0.022, 0.032, "Head"),
            (Vector((side_x * 0.078, 0.024, 1.548)), 0.020, 0.028, "Head"),
            (Vector((side_x * 0.074, 0.032, 1.490)), 0.014, 0.018, "Head"),
            (Vector((side_x * 0.068, 0.036, 1.455)), 0.006, 0.009, "Head"),
        ], uv_hair, segs=8)
    add_anatomic_loft([
        (Vector((-0.068, 0.052, 1.610)), 0.014, 0.018, "Head"),
        (Vector((-0.016, 0.078, 1.604)), 0.018, 0.018, "Head"),
        (Vector(( 0.052, 0.066, 1.612)), 0.012, 0.015, "Head"),
    ], uv_hair, segs=8)

    add_anatomic_loft([
        (Vector((0.0, -0.010, 1.612)), 0.086, 0.096, "Head"),
        (Vector((0.0, -0.008, 1.632)), 0.085, 0.094, "Head"),
    ], uv_strap, segs=14, cap_end=False)

    # --- D. RELAXED BENT-ELBOW ARMS, CRINKLED JACKET SLEEVES & GLOVED HANDS ---
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        add_anatomic_loft([
            (Vector((sgn * 0.152, 0.004, 1.328)), 0.054, 0.052, "Chest"),
            (Vector((sgn * 0.186, -0.004, 1.280)), 0.050, 0.048, f"UpperArm.{side}"),
            (Vector((sgn * 0.214, -0.014, 1.155)), 0.046, 0.044, f"UpperArm.{side}"),
            (Vector((sgn * 0.222, -0.010, 1.060)), 0.044, 0.042, f"Forearm.{side}"),  # Elbow fold
            (Vector((sgn * 0.232,  0.025, 0.960)), 0.038, 0.037, f"Forearm.{side}"),  # Rolled cuff
        ], uv_jacket, segs=10)
        add_anatomic_loft([
            (Vector((sgn * 0.232, 0.025, 0.960)), 0.030, 0.029, f"Forearm.{side}"),
            (Vector((sgn * 0.238, 0.052, 0.890)), 0.027, 0.024, f"Hand.{side}"),
        ], uv_skin_neck, segs=8)
        # Relaxed dark fingerless tactical glove palm + slightly curved finger mass + thumb
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.236, 0.062, 0.855)), Vector((0.032, 0.058, 0.068)), (18, 0, sgn * -6), f"Hand.{side}", vert_weights, uv_boots, 0.006)
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.224, 0.080, 0.806)), Vector((0.026, 0.048, 0.048)), (32, 0, sgn * -12), f"Hand.{side}", vert_weights, uv_skin_neck, 0.005)
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.208, 0.088, 0.842)), Vector((0.016, 0.032, 0.022)), (22, 0, sgn * 16), f"Hand.{side}", vert_weights, uv_skin_neck, 0.004)

    # --- E. BAGGY MOTTLED CARGO TROUSERS & CHUNKY LACED COMBAT BOOTS TO Z=0.0 ---
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        add_anatomic_loft([
            (Vector((sgn * 0.098, 0.00, 0.88)), 0.092, 0.094, f"Thigh.{side}"),
            (Vector((sgn * 0.106, 0.01, 0.68)), 0.082, 0.084, f"Thigh.{side}"),
            (Vector((sgn * 0.110, 0.02, 0.49)), 0.068, 0.070, f"Shin.{side}"),   # Baggy knee
            (Vector((sgn * 0.112, 0.00, 0.30)), 0.066, 0.068, f"Shin.{side}"),   # Trouser fold above boot!
            (Vector((sgn * 0.112, 0.00, 0.23)), 0.058, 0.060, f"Shin.{side}"),
        ], uv_trousers, segs=10)
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.180, 0.010, 0.67)), Vector((0.030, 0.102, 0.145)), (0, 0, 0), f"Thigh.{side}", vert_weights, uv_trousers, 0.006)
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.110, 0.058, 0.49)), Vector((0.084, 0.040, 0.088)), (0, 0, 0), f"Shin.{side}", vert_weights, uv_strap, 0.006)
        # Chunky rugged combat boot shaft, toe box & lugged sole
        add_anatomic_loft([
            (Vector((sgn * 0.112, 0.00, 0.25)), 0.056, 0.058, f"Shin.{side}"),
            (Vector((sgn * 0.112, 0.00, 0.09)), 0.052, 0.056, f"Foot.{side}"),
        ], uv_boots, segs=10)
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.112, 0.052, 0.056)), Vector((0.102, 0.244, 0.076)), (0, 0, 0), f"Foot.{side}", vert_weights, uv_boots, 0.012)
        add_skinned_box(bm, uv_layer, Vector((sgn * 0.112, 0.056, 0.016)), Vector((0.110, 0.254, 0.032)), (0, 0, 0), f"Foot.{side}", vert_weights, uv_strap, 0.004)

    # --- F. IMPORT SCULTA HARD-SURFACE PROPS (Goggles, Chest Scanner, Belt Buckle) ---
    props_path = CAD_DIR / "lyra_props_cad.glb"
    bpy.ops.import_scene.gltf(filepath=str(props_path))
    prop_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for pobj in prop_objs:
        pname = pobj.name.lower()
        if "goggles_frame" in pname:
            target_xform = Matrix.Translation(Vector((0.0, 0.086, 1.622))) @ Euler((math.radians(-18), 0, 0)).to_matrix().to_4x4()
            bname, uvr = "Head", uv_goggles_metal
        elif "goggles_lens" in pname:
            target_xform = Matrix.Translation(Vector((0.0, 0.086, 1.622))) @ Euler((math.radians(-18), 0, 0)).to_matrix().to_4x4()
            bname, uvr = "Head", uv_goggles_glass
        elif "chest_scanner" in pname:
            target_xform = Matrix.Translation(Vector((-0.026, 0.112, 1.215))) @ Euler((math.radians(-8), 0, math.radians(-4))).to_matrix().to_4x4()
            bname, uvr = "Chest", uv_strap
        elif "scanner_led" in pname:
            target_xform = Matrix.Translation(Vector((-0.026, 0.112, 1.215))) @ Euler((math.radians(-8), 0, math.radians(-4))).to_matrix().to_4x4()
            bname, uvr = "Chest", uv_scanner_led
        elif "belt_buckle" in pname:
            target_xform = Matrix.Translation(Vector((0.0, 0.098, 0.960)))
            bname, uvr = "Hips", uv_goggles_metal
        else:
            bpy.data.objects.remove(pobj, do_unlink=True)
            continue

        tbm = bmesh.new()
        tbm.from_mesh(pobj.data)
        bmesh.ops.transform(tbm, matrix=target_xform @ pobj.matrix_world, verts=tbm.verts)
        vmap = {tv: bm.verts.new(tv.co) for tv in tbm.verts}
        for nv in vmap.values():
            vert_weights[nv] = [(bname, 1.0)]
        pfs = []
        for tf in tbm.faces:
            try:
                nf = bm.faces.new([vmap[tv] for tv in tf.verts])
                nf.smooth = True
                pfs.append(nf)
            except ValueError:
                pass
        tbm.free()
        bm.normal_update()
        project_faces_box_to_rect(bm, pfs, uv_layer, uvr)
        bpy.data.objects.remove(pobj, do_unlink=True)

    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    mesh = bpy.data.meshes.new("LyraMesh")
    bm.to_mesh(mesh)
    mesh.materials.append(lyra_mat)

    lyra_obj = bpy.data.objects.new("LyraCharacter", mesh)
    bpy.context.scene.collection.objects.link(lyra_obj)

    bone_set = {bn for wl in vert_weights.values() for bn, _ in wl}
    for bn in sorted(bone_set):
        lyra_obj.vertex_groups.new(name=bn)
    for bmv, wlist in vert_weights.items():
        if bmv.is_valid:
            for bn, w in wlist:
                lyra_obj.vertex_groups[bn].add([bmv.index], w, "REPLACE")
    bm.free()

    # Build 22-bone Humanoid Armature
    arm_data = bpy.data.armatures.new("LyraArmature")
    arm_obj = bpy.data.objects.new("LyraArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    def lb(bn, h, t, parent=None):
        eb = arm_data.edit_bones.new(bn)
        eb.head = Vector(h)
        eb.tail = Vector(t)
        if parent:
            eb.parent = arm_data.edit_bones[parent]
        return eb

    lb("Root", (0, 0, 0), (0, 0.15, 0))
    lb("Hips", (0, 0, 0.88), (0, 0, 1.00), "Root")
    lb("Spine", (0, 0, 1.00), (0, 0, 1.15), "Hips")
    lb("Chest", (0, 0, 1.15), (0, 0, 1.38), "Spine")
    lb("Neck", (0, 0, 1.38), (0, 0, 1.46), "Chest")
    lb("Head", (0, 0, 1.46), (0, 0, 1.66), "Neck")

    for side, sgn in (("L", -1.0), ("R", 1.0)):
        lb(f"UpperArm.{side}", (sgn * 0.175, -0.002, 1.30), (sgn * 0.222, -0.010, 1.060), "Chest")
        lb(f"Forearm.{side}", (sgn * 0.222, -0.010, 1.060), (sgn * 0.238, 0.052, 0.890), f"UpperArm.{side}")
        lb(f"Hand.{side}", (sgn * 0.238, 0.052, 0.890), (sgn * 0.224, 0.080, 0.806), f"Forearm.{side}")
        lb(f"Thigh.{side}", (sgn * 0.105, 0.00, 0.88), (sgn * 0.110, 0.02, 0.49), "Hips")
        lb(f"Shin.{side}", (sgn * 0.110, 0.02, 0.49), (sgn * 0.112, 0.00, 0.10), f"Thigh.{side}")
        lb(f"Foot.{side}", (sgn * 0.112, 0.00, 0.10), (sgn * 0.112, 0.16, 0.04), f"Shin.{side}")

    bpy.ops.object.mode_set(mode="OBJECT")
    lyra_obj.parent = arm_obj
    ensure_bone_weights(lyra_obj, arm_obj)

    # Bake 4 expressive Humanoid NLA Animations
    bpy.context.scene.render.fps = 30

    def lyra_idle_breathing(arm):
        for f, chest_x, hip_y, head_z, arm_x in [
            (0, 0.0, 0.0, 0.0, 0.0),
            (45, 2.2, 1.2, 4.0, 1.5),
            (90, 0.0, 0.0, 0.0, 0.0),
        ]:
            add_pose_key(arm, "Chest", f, None, (chest_x, 0, 0))
            add_pose_key(arm, "Hips", f, (0, 0, -0.004 if chest_x > 0 else 0.0), (0, 0, hip_y))
            add_pose_key(arm, "Head", f, None, (-chest_x * 0.6, 0, head_z))
            add_pose_key(arm, "UpperArm.L", f, None, (arm_x, -2.5, 0))
            add_pose_key(arm, "UpperArm.R", f, None, (-arm_x, 2.5, 0))

    def lyra_idle_look(arm):
        add_pose_key(arm, "Head", 0, None, (0, 0, 0))
        add_pose_key(arm, "Chest", 0, None, (0, 0, 0))
        add_pose_key(arm, "Head", 28, None, (-4, 0, 22))
        add_pose_key(arm, "Chest", 28, None, (0, 0, 8))
        add_pose_key(arm, "Head", 62, None, (3, 0, -24))
        add_pose_key(arm, "Chest", 62, None, (0, 0, -8))
        add_pose_key(arm, "Head", 96, None, (0, 0, 0))
        add_pose_key(arm, "Chest", 96, None, (0, 0, 0))

    def lyra_walk(arm):
        # 30-frame 1.0s walk cycle with subtle hip drop + knee flex + arm counter-swing
        keys = [
            (0,  0.00,  22, -16, -20, 26, -16,  14,  18),
            (7,  0.02,   4,  -6,   0,  8, -32,   4,  -4),
            (15, 0.00, -20,  26,  22, -16,  14, -16, -18),
            (22, 0.02,   0,   8,   4,  -6,  -4, -32,   4),
            (30, 0.00,  22, -16, -20, 26, -16,  14,  18),
        ]
        for f, hz, th_l, sh_l, th_r, sh_r, arm_l, arm_r, chest_z in keys:
            add_pose_key(arm, "Hips", f, (0, 0, hz), (0, 0, -chest_z * 0.45))
            add_pose_key(arm, "Chest", f, None, (3, 0, chest_z * 0.45))
            add_pose_key(arm, "Thigh.L", f, None, (th_l, 0, 0))
            add_pose_key(arm, "Shin.L", f, None, (sh_l, 0, 0))
            add_pose_key(arm, "Thigh.R", f, None, (th_r, 0, 0))
            add_pose_key(arm, "Shin.R", f, None, (sh_r, 0, 0))
            add_pose_key(arm, "UpperArm.L", f, None, (arm_l, -2, 0))
            add_pose_key(arm, "Forearm.L", f, None, (16, 0, 0))
            add_pose_key(arm, "UpperArm.R", f, None, (arm_r, 2, 0))
            add_pose_key(arm, "Forearm.R", f, None, (16, 0, 0))

    def lyra_talk_gesture(arm):
        add_pose_key(arm, "Head", 0, None, (0, 0, 0))
        add_pose_key(arm, "UpperArm.R", 0, None, (0, 3, 0))
        add_pose_key(arm, "Forearm.R", 0, None, (12, 0, 0))
        add_pose_key(arm, "UpperArm.R", 16, None, (26, 8, -12))
        add_pose_key(arm, "Forearm.R", 16, None, (58, 0, 14))
        add_pose_key(arm, "Head", 16, None, (-6, 4, 8))
        add_pose_key(arm, "UpperArm.L", 28, None, (18, -6, 8))
        add_pose_key(arm, "Forearm.L", 28, None, (42, 0, -10))
        add_pose_key(arm, "Head", 36, None, (4, -3, -6))
        add_pose_key(arm, "UpperArm.R", 54, None, (0, 3, 0))
        add_pose_key(arm, "Forearm.R", 54, None, (12, 0, 0))
        add_pose_key(arm, "UpperArm.L", 54, None, (0, -3, 0))
        add_pose_key(arm, "Forearm.L", 54, None, (12, 0, 0))
        add_pose_key(arm, "Head", 54, None, (0, 0, 0))

    bake_action_to_nla(arm_obj, "idle_breathing", lyra_idle_breathing)
    bake_action_to_nla(arm_obj, "idle_look", lyra_idle_look)
    bake_action_to_nla(arm_obj, "walk", lyra_walk)
    bake_action_to_nla(arm_obj, "talk_gesture", lyra_talk_gesture)

    export_glb(MODEL_DIR / "npc_lyra_legacy.glb", [arm_obj, lyra_obj])


def clamp01(x: float) -> float:
    return 0.0 if x < 0.0 else (1.0 if x > 1.0 else x)


if __name__ == "__main__":
    generate_service_pistol()
    generate_fp_arms()
    # The live cast is built separately by generate_cast.py.
    # Call generate_lyra() explicitly for the legacy comparison model.
