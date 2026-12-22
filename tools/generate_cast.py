"""Adapt CC0 MakeHuman pedestrians from Revline for Godot. See ASSET_MANIFEST.md."""

import hashlib
import io
import json
import os
import struct
import subprocess
import tempfile
from pathlib import Path
from math import sin, cos, pi, atan2, acos, hypot
from urllib.request import urlopen

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/models"
CACHE = Path(os.getenv("GENESIS_CAST_CACHE", Path(tempfile.gettempdir()) / "genesis_internet")).resolve()
REV = "bb0160de9f7f69a4701146080eb53e7d7553c44c"
SOURCE = f"https://raw.githubusercontent.com/afraprg/revline/{REV}/client/assets/characters"
CAST = {
    "elias": ("m-old-caucasian", 1.775, "5c644c", "46443b"),
    "lyra": ("f-young-caucasian", 1.695, "396366", "403d38"),
    "silas": ("m-middle-asian", 1.735, "9b633d", "49413b"),
    "nara": ("f-middle-african", 1.685, "62877a", "394846"),
    "scavenger": ("m-young-caucasian", 1.770, "725640", "393738"),
    "archivist": ("m-middle-african", 1.750, "405362", "3d4044"),
}


def prepare():
    CACHE.mkdir(parents=True, exist_ok=True)
    hashes = json.loads((ROOT / "tools/cast_sources.json").read_text())
    for file, digest in hashes.items():
        target = CACHE / file
        if not target.exists():
            with urlopen(f"{SOURCE}/{file}", timeout=60) as r:
                data = r.read()
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError(file)
            target.write_bytes(data)
        if hashlib.sha256(target.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unexpected source content: {target}")
    subprocess.run(
        ["node", ROOT / "tools/unpack_cast.cjs", *[v[0] for v in CAST.values()]], cwd=CACHE, check=True
    )


def rotate_between(a, b):
    """Shortest arc between two segment directions."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    return Rotation.from_quat([*np.cross(a, b), 1 + np.dot(a, b)])


class Rig:
    def __init__(self, nodes, xyz, normals, ids, weights, height):
        self.nodes = nodes
        self.joints = {n["name"]: i for i, n in enumerate(nodes)}
        parents = {child: i for i, n in enumerate(nodes) for child in n.get("children", [])}
        rest = np.zeros((len(nodes), 3))
        for i, n in enumerate(nodes):
            rest[i] = n["translation"]
            if i:
                rest[i] += rest[parents[i]]
            n.pop("extras", None)
        # Lower the source A-pose to a relaxed patrol stance in bind space.
        # Finger joints inherit the wrist transform. Keep shoe soles horizontal.
        rotations = {}
        for s, k in [(1, "l"), (-1, "r")]:
            arm, elbow, wrist, hip, knee, foot = [
                self.joints[f"{j}_{k}"] for j in ("upperarm", "lowerarm", "hand", "thigh", "calf", "foot")
            ]
            rotations[arm] = rotate_between(rest[elbow] - rest[arm], np.array([s * 0.26, -1, -0.08]))
            rotations[elbow] = rotate_between(rest[wrist] - rest[elbow], np.array([s * 0.04, -1, 0.33]))
            rotations[hip] = rotations[knee] = Rotation.from_euler("z", -s * 4, degrees=True)
            rotations[foot] = Rotation.identity()
        new = rest.copy()
        matrices = []
        for i in range(len(nodes)):
            if i:
                rotations.setdefault(i, rotations[parents[i]])
                new[i] = new[parents[i]] + rotations[parents[i]].apply(rest[i] - rest[parents[i]])
            else:
                rotations[i] = Rotation.identity()
            matrices.append(rotations[i].as_matrix())
        transforms = np.array(matrices)[ids]
        pos = np.einsum("nkij,nkj->nki", transforms, xyz[:, None] - rest[ids]) + new[ids]
        xyz[:] = np.einsum("nk,nki->ni", weights, pos)
        normals[:] = np.einsum("nk,nkij,nj->ni", weights, transforms, normals)
        normals /= np.linalg.norm(normals, axis=1, keepdims=True).clip(0.0001)
        offset = np.array([0, xyz[:, 1].min(), 0])
        scale = height / np.ptp(xyz[:, 1])
        xyz[:] = (xyz - offset) * scale
        self.rest = (new - offset) * scale
        for i, n in enumerate(nodes):
            n["translation"] = (self.rest[i] - (self.rest[parents[i]] if i else 0)).tolist()

    def pose(self, clip, t, duration):
        a = 2 * pi * t
        breath = sin(a)
        pose = {
            "spine_03": (-1.4 * breath, 0, 0),
            "neck_01": (0.9 * breath, 0, 0),
            "upperarm_l": (-3 + breath, 0, 1),
            "upperarm_r": (2 - breath, 0, -1),
        }
        root = self.rest[0].copy()
        if clip == "idle_look":
            pose["head"] = (4 * breath, 31 * breath, 3 * breath)
            pose["spine_03"] = (0, 8 * breath, 0)
        elif clip == "talk_gesture":
            lift = (1 - cos(a)) * 0.5
            pose["upperarm_r"] = (-26 * lift, 0, -13 * lift)
            pose["lowerarm_r"] = ((-51 + 9 * sin(3 * a)) * lift, 24 * lift, 13 * lift)
            pose["hand_r"] = (10 * breath, 0, 18 * lift)
            pose["head"] = (5 * sin(a * 2), 6 * breath, 0)
        elif clip == "walk":
            stride = 1.45 * duration / 2
            root[1] += -0.077 + 0.021 * sin(a) ** 2
            pose["spine_03"] = (4, 6 * cos(a), 0)
            for s, k in [(-1, "r"), (1, "l")]:
                u = ((t + (0 if s == 1 else 0.5)) % 1) * 2
                h = 0
                z = stride * (0.5 - u)
                if u > 1:
                    v = u - 1
                    h = 0.102 * sin(pi * v) ** 2
                    z = stride * (-0.5 - v + 6 * v * v - 4 * v**3)
                # Two-link IK in the sagittal plane, retaining the original X offsets.
                hip, knee, ankle = [
                    self.rest[self.joints[j + "_" + k]] for j in ("thigh", "calf", "foot")
                ]
                y = hip[1] - ankle[1] + root[1] - self.rest[0, 1] - h
                z += ankle[2] - hip[2]
                d = hypot(y, z)
                upper, lower = knee - hip, ankle - knee
                l1, l2 = np.linalg.norm(upper[1:]), np.linalg.norm(lower[1:])
                assert d <= l1 + l2
                thigh = -atan2(z, y) - acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))
                calf = thigh + pi - acos((l1 * l1 + l2 * l2 - d * d) / (2 * l1 * l2))
                thigh += atan2(upper[2], -upper[1])
                calf += atan2(lower[2], -lower[1])
                for label, r in [("thigh", thigh), ("calf", calf - thigh), ("foot", -calf)]:
                    pose[label + "_" + k] = (np.degrees(r), 0, 0)
                pose["upperarm_" + k] = (s * 22 * cos(a), 0, s * 3)
                pose["lowerarm_" + k] = (-9 + 7 * s * cos(a), 0, 0)
        return pose, root.tolist()


class Model:
    def __init__(self, name):
        self.name = name
        source, height, shirt, trousers = CAST[name]
        mesh = json.loads((CACHE / (source + ".json")).read_text())
        vertices, faces = np.unique(mesh["faces"], return_inverse=True)

        def attr(key, n):
            return np.array(mesh["attrs"][key], dtype=float).reshape(-1, n)[vertices]

        xyz = attr("POSITION", 3)
        norm = attr("NORMAL", 3)
        ids = attr("JOINTS_0", 4).astype(int)
        weights = attr("WEIGHTS_0", 4)
        weights /= weights.sum(axis=1, keepdims=True)
        self.rig = Rig(mesh["nodes"], xyz, norm, ids, weights, height)
        self.ids, self.weights = ids.tolist(), weights.tolist()
        self.xyz, self.norm = xyz.tolist(), norm.tolist()
        self.uv = attr("TEXCOORD_0", 2).tolist()
        self.faces = faces.reshape(-1, 3).tolist()
        self.led = []
        # Use the author's garment masks to tint clothing independently of skin.
        colors = attr("COLOR_0", 4)
        image = Image.open(CACHE / (source + ".webp")).convert("RGBA")
        uv = np.array(self.uv)
        pixels = np.array(image, dtype=float)
        tint = np.ones((len(colors), 3))
        skin = colors[:, 1] > 0.5
        tint[skin] = 0.70 if name in ("nara", "archivist") else [0.46, 0.38, 0.32]
        eye = colors[:, 0] < 0.1
        eye_y = xyz[eye, 1].mean()
        # Separate the simplified hair cards from the scalp and darken the roots.
        hair = (colors[:, 0] > 0.58) & (colors[:, 0] < 0.62)
        pivot = [0, eye_y, 0.023]
        xyz[hair] += (xyz[hair] - pivot) * [0.055, 0.038, 0.055]
        scalp = skin & (xyz[:, 1] > eye_y + 0.063)
        tint[scalp] = [0.055, 0.043, 0.033]
        self.xyz = xyz.tolist()
        # Keep the silhouette at the specified height even after card expansion.
        for point in self.xyz:
            if point[1] > eye_y + 0.075:
                point[1] = min(height, point[1])
        tint[colors[:, 3] > 0.8] = 0.7
        # Repaint the packed outfit islands while keeping their baked folds.
        for mask, value in [
            (colors[:, 2] > 0.8, shirt),
            ((colors[:, 2] > 0.3) & (colors[:, 2] < 0.8), trousers),
        ]:
            if not mask.any():
                continue
            region = Image.new("L", image.size)
            draw = ImageDraw.Draw(region)
            for tri in self.faces:
                if mask[tri[0]]:
                    draw.polygon((uv[tri] * image.size).ravel().tolist(), 255)
            select = np.asarray(region.filter(ImageFilter.MaxFilter(7))) > 0
            cloth = pixels[select, :3]
            luma = cloth.mean(axis=1)
            shade = np.clip(luma / np.median(luma).clip(10), 0.36, 1.56)
            if name in ("lyra", "nara", "scavenger") and value == shirt:
                shade = np.where((cloth[:, 0] > cloth[:, 2]) | (luma > 130), 1, shade)
            wear = np.random.default_rng(17).normal(0, 9, len(shade))
            pixels[select, :3] = np.array(list(bytes.fromhex(value))) * shade[:, None] + wear[:, None]
        tint[colors[:, 2] > 0.3] = 0.44 if name in ("silas", "elias") else 0.56
        tint[(colors[:, 0] > 0.43) & (colors[:, 0] < 0.47)] = [0.18, 0.135, 0.105]
        if name == "nara":
            # Cover the shorts and legs with field trousers, retaining the shoe mesh.
            lower_body = np.isin(ids[np.arange(len(ids)), weights.argmax(axis=1)], range(1, 10))
            cloth = lower_body & (xyz[:, 1] < 0.85) & (xyz[:, 1] > 0.065)
            hidden = lower_body & (xyz[:, 1] > 0.70) & (xyz[:, 1] < 0.91)
            for v in np.flatnonzero(hidden):
                self.xyz[v][0] *= 0.89
                self.xyz[v][2] *= 0.84
            for v in np.flatnonzero(cloth):
                self.uv[v] = [0.982, 0.982]
                tint[v] = [0.66, 0.68, 0.62]
            pixels[-54:, -54:] = [59, 65, 61, 255]
        self.ao = tint.tolist()
        image = Image.fromarray(np.clip(pixels, 0, 255).astype("uint8")).resize(
            (512, 512), Image.Resampling.LANCZOS
        )
        # Preserve the pupil and catchlight at 512px by giving both eyes a
        # dedicated island in unused atlas space. Align with the source sockets.
        occupied = Image.new("L", (512, 512))
        painter = ImageDraw.Draw(occupied)
        atlas_uv = np.asarray(self.uv) * 512
        for tri in self.faces:
            painter.polygon(atlas_uv[tri].ravel().tolist(), 255)
        space = np.asarray(occupied)
        ox, oy = next(
            (x, y)
            for y in range(468, 0, -8)
            for x in range(468, 0, -8)
            if not space[y : y + 44, x : x + 44].any()
        )
        x, y = ox + 22, oy + 22
        paint = ImageDraw.Draw(image)
        paint.rectangle((ox + 2, oy + 2, ox + 41, oy + 41), "#978b80")
        iris = "#526258" if name in ("lyra", "elias") else "#533729"
        for radius, color in [(6, "#251f1e"), (5, iris), (3, "#141216")]:
            paint.ellipse((x - radius, y - radius, x + radius, y + radius), color)
        paint.rectangle((x - 2, y - 3, x - 1, y - 2), "#fcf4dc")
        for v in np.flatnonzero(eye):
            px, py, _ = xyz[v]
            self.uv[v] = [
                (x + 0.5 + (abs(px) - 0.030) * 1000) / 512,
                (y + 0.5 - (py - eye_y + 0.0015) * 1000) / 512,
            ]
            self.ao[v] = [0.45, 0.45, 0.45]
        buf = io.BytesIO()
        image.save(buf, format="PNG")
        self.texture = buf.getvalue()
        self.gear = []
        self.equipment()
        triangles = len(self.faces) + len(self.gear) + len(self.led)
        assert 2500 <= triangles <= 4500
        assert abs(np.min(self.xyz, axis=0)[1]) < 1e-6
        assert abs(np.max(self.xyz, axis=0)[1] - height) < 1e-6
        print(name, triangles, "triangles", height, "m")

    def equipment(self):
        # Field equipment is sized in mm against the individual fitted outfits.
        chest, hips, head = "spine_03", "pelvis", "head"
        leather = "563b2a"
        dark = "2d2926"
        brass = "aa9268"
        canvas = "75654a"
        name = self.name

        def shell(bone, color, rows, n=10, rotation=None, led=False):
            first = len(self.xyz)
            rings = []
            for y, x, z, a, b in rows:
                angle = np.linspace(0, 2 * pi, n, endpoint=False) + (pi / 4 if n == 4 else 0)
                r = np.sqrt(2) if n == 4 else 1
                rings.append(
                    np.stack(
                        [x + r * a * np.sin(angle), np.full(n, y), z + r * b * np.cos(angle)], axis=1
                    )
                )
            p = np.array(rings)
            if rotation:
                pivot, degrees = rotation
                p = (p - pivot) @ Rotation.from_euler("xyz", degrees, degrees=True).as_matrix().T + pivot
            faces = self.led if led else self.gear
            for j, ring in enumerate(p):
                for i, pt in enumerate(ring):
                    across = ring[(i + 1) % n] - ring[i - 1]
                    up = p[min(j + 1, len(p) - 1), i] - p[max(0, j - 1), i]
                    normal = np.cross(across, up)
                    self.norm.append(normal / np.linalg.norm(normal))
                    self.xyz.append(pt * 0.001)
                    self.uv.append([i / n, j / (len(p) - 1)])
                    self.ao.append(
                        (np.array(list(bytes.fromhex(color))) / 255) ** 2.2
                        * (0.60 + 0.4 * j / (len(p) - 1))
                    )
                    self.ids.append([self.rig.joints[bone], 0, 0, 0])
                    self.weights.append([1, 0, 0, 0])
                    if j:
                        k = first + j * n + i
                        h = first + j * n + (i + 1) % n
                        faces.extend([[k - n, h - n, h], [k - n, h, k]])
            for base, sign in [(first, -1), (first + (len(p) - 1) * n, 1)]:
                for i in range(1, n - 1):
                    faces.append([base, base + i, base + i + 1][::sign])

        def box(bone, color, pos, size, rot=(0, 0, 0), led=False):
            x, y, z = pos
            a, h, b = np.array(size) / 2
            shell(bone, color, [(y - h, x, z, a, b), (y + h, x, z, a, b)], 4, (pos, rot), led)

        def pouch(x, y, z, angle, base=leather):
            rot = (0, angle, 0)
            axis = Rotation.from_euler("y", angle, degrees=True).apply([0, 0, 1])
            box(hips, base, (x, y, z), (99, 113, 60), rot)
            box(hips, base, np.array([x, y + 26, z]) + axis * 33, (105, 53, 15), rot)
            box(hips, brass, np.array([x, y + 17, z]) + axis * 42, (18, 17, 7), rot)

        width, depth, mid, belt = {
            "elias": (211, 178, 26, 1028),
            "lyra": (154, 118, 31, 964),
            "silas": (175, 133, 23, 985),
            "nara": (197, 150, 30, 925),
            "scavenger": (182, 137, 22, 1020),
            "archivist": (195, 150, 32, 1010),
        }[name]
        shell(hips, dark, [(belt - 26, 0, mid, width, depth), (belt + 24, 0, mid, width - 6, depth)], 16)
        box(hips, brass, (0, belt, mid + depth), (69, 47, 15))
        box(hips, leather, (0, belt, mid + depth + 8), (42, 28, 6))
        pouch(-width * 0.63, belt - 26, mid + depth * 0.78, -31, canvas if name == "nara" else leather)
        if name not in ("nara", "archivist"):
            pouch(width * 0.63, belt - 28, mid + depth * 0.78, 31)
        if name in ("nara", "silas", "elias", "archivist"):
            for suffix in ("l", "r"):
                leg = "calf_" + suffix
                foot = self.rig.rest[self.rig.joints["foot_" + suffix]] * 1000
                x, _, z = foot
                # Tuck the trouser legs into the boot cuffs.
                for v, point in enumerate(self.xyz):
                    if not (0.07 < point[1] < 0.265 and point[0] * x > 0):
                        continue
                    if self.ids[v][0] != self.rig.joints[leg]:
                        continue
                    factor = np.clip(min((point[1] - 0.07) / 0.04, (0.265 - point[1]) / 0.035), 0, 1)
                    for axis in (0, 2):
                        point[axis] += (foot[axis] / 1000 - point[axis]) * 0.48 * factor
                shell(leg, dark, [(65, x, z, 59, 68), (183, x, z, 65, 76), (239, x, z, 70, 80)], 8)
                shell(leg, leather, [(204, x, z, 70, 79), (227, x, z, 70, 80)], 6)
        if name in ("lyra", "silas", "scavenger"):
            neck = {"lyra": 1423, "silas": 1443, "scavenger": 1494}[name]
            shell(chest, dark, [(neck - 24, 0, 31, 99, 99), (neck + 16, 0, 31, 85, 91)], 10)
        if name in ("lyra", "scavenger"):
            y = 1230 if name == "lyra" else 1300
            box(chest, canvas, (0, y, -133), (265, 363, 148))
            box(chest, leather, (0, y + 105, -184), (276, 121, 78))
            for s in (-1, 1):
                shell(
                    chest,
                    leather,
                    [
                        (y - 220, s * 105, 121, 22, 15),
                        (y - 29, s * 95, 155, 23, 14),
                        (y + 63, s * 98, 142, 24, 14),
                        (y + 151, s * 112, 88, 23, 16),
                        (y + 194, s * 115, -18, 21, 72),
                    ],
                    6,
                )
                box(chest, brass, (s * 97, y + 47, 161), (48, 21, 11), (14, s * 12, 0))
            if name == "lyra":
                box(chest, dark, (0, 1221, 166), (104, 128, 38))
                box(chest, brass, (0, 1233, 187), (90, 79, 8))
                box(chest, "142327", (0, 1233, 192), (75, 65, 7))
                for i in range(4):
                    box(chest, "275458", (-22 + i * 14, 1227, 197), (6, 9 + i % 3 * 10, 3), led=True)
                box(chest, brass, (0, 1177, 185), (52, 9, 6))
            else:
                shell(
                    head, dark, [(1498, 0, 107, 45, 49), (1557, 0, 101, 90, 76), (1618, 0, 115, 61, 55)]
                )
                for s in (-1, 1):
                    pos = (s * 65, 1553, 151)
                    shell(
                        head,
                        canvas,
                        [(1534, pos[0], 151, 32, 32), (1572, pos[0], 151, 32, 32)],
                        8,
                        (pos, (90, s * 29, 0)),
                    )
                    for i in range(3):
                        box(head, dark, (s * 75, 1542 + i * 10, 171), (38, 6, 6), (0, s * 29, 0))
            y = 1630 if name == "lyra" else 1650
            shell(head, leather, [(y - 13, 0, 41, 87, 109), (y + 15, 0, 41, 88, 109)], 14)
            for s in (-1, 1):
                for color, r, z in [(dark, 35, 141), (brass, 30, 154), ("283a40", 25, 159)]:
                    pivot = (s * 37, y, z)
                    shell(
                        head,
                        color,
                        [(y - 6, s * 37, z, r, r), (y + 6, s * 37, z, r, r)],
                        8,
                        (pivot, (90, s * 10, 0)),
                    )
        elif name == "silas":
            for i in range(3):
                box(hips, "897b61", (35 - i * 32, 955, 184), (15, 162 + 22 * i, 16), (0, 0, -8))
            box(hips, leather, (0, 898, 201), (127, 104, 24))
            shell(
                head,
                dark,
                [
                    (1630, 0, 30, 101, 121),
                    (1662, 0, 28, 105, 128),
                    (1713, 0, 24, 96, 125),
                    (1735, 0, 22, 66, 94),
                ],
                14,
            )
            box(head, dark, (0, 1637, 156), (169, 11, 84), (8, 0, 0))
            box(head, brass, (0, 1678, 157), (54, 25, 10))
        else:
            y = {"elias": 1490, "nara": 1374, "archivist": 1463}[name]
            color = {"elias": "763e2a", "nara": "c1b79a", "archivist": "526676"}[name]
            shell(
                chest,
                color,
                [
                    (y - 80, 0, 42, 81, 113),
                    (y - 47, 0, 40, 124, 126),
                    (y - 25, 0, 36, 119, 121),
                    (y - 11, 0, 28, 132, 131),
                    (y + 24, 0, 22, 116, 115),
                    (y + 39, 0, 15, 93, 89),
                ],
                14,
            )
            front = 220 if name == "elias" else 181
            shell(
                chest,
                leather,
                [
                    (belt + 12, -111, front - 38, 22, 13),
                    (1150, -65, front, 22, 13),
                    (1280, 24, front - 7, 22, 13),
                    (y - 87, 109, 142, 22, 14),
                    (y - 30, 134, 26, 21, 48),
                ],
                6,
            )
            if name == "nara":
                hem_start = len(self.xyz)
                shell(
                    hips,
                    "42554e",
                    [(688, 0, 22, 223, 165), (825, 0, 26, 211, 159), (918, 0, 29, 191, 141)],
                    16,
                )
                for v in range(hem_start, len(self.xyz)):
                    x, y, _ = self.xyz[v]
                    follow = np.clip((0.91 - y) / 0.23, 0, 0.96)
                    left = np.clip(0.5 + x / 0.28, 0, 1)
                    self.ids[v] = [self.rig.joints[j] for j in ("pelvis", "thigh_l", "thigh_r", "Root")]
                    self.weights[v] = [1 - follow, follow * left, follow * (1 - left), 0]
                for w, h in [(13, 56), (56, 13)]:
                    box(hips, "e5dbc4", (-123, belt - 9, mid + depth * 0.78 + 40), (w, h, 9), (0, -31, 0))
                box("upperarm_l", "984435", (179, 1281, 71), (82, 54, 12), (0, 10, -14))
                for w, h in [(10, 36), (36, 10)]:
                    box("upperarm_l", "e8e3c9", (181, 1281, 79), (w, h, 6), (0, 10, -14))
            elif name == "archivist":
                box(hips, leather, (-189, 873, 13), (108, 218, 202))
                box(hips, canvas, (-231, 930, 13), (36, 83, 211))
                for i in range(3):
                    box(chest, brass, (0, 1396 - i * 31, 162), (84 - i * 10, 11, 9))

    def export(self):
        data = bytearray()
        views, accessors, animations = [], [], []

        def view(blob):
            views.append(dict(buffer=0, byteOffset=len(data), byteLength=len(blob)))
            data.extend(blob)
            data.extend(bytes(-len(data) % 4))
            return len(views) - 1

        def acc(values, kind, integer=False):
            a = np.asarray(values, dtype="<u2" if integer else "<f4")
            assert np.isfinite(a).all()
            item = dict(
                bufferView=view(a.tobytes()),
                componentType=5123 if integer else 5126,
                count=len(a),
                type=kind,
            )
            if kind in ("SCALAR", "VEC3"):
                item.update(
                    min=np.atleast_1d(a.min(axis=0)).tolist(), max=np.atleast_1d(a.max(axis=0)).tolist()
                )
            accessors.append(item)
            return len(accessors) - 1

        attrs = dict(
            COLOR_0=acc(self.ao, "VEC3"),
            POSITION=acc(self.xyz, "VEC3"),
            NORMAL=acc(self.norm, "VEC3"),
            TEXCOORD_0=acc(self.uv, "VEC2"),
            JOINTS_0=acc(self.ids, "VEC4", True),
            WEIGHTS_0=acc(self.weights, "VEC4"),
        )
        primitives, materials = [], []
        for i, indices in enumerate([self.faces, self.gear, self.led]):
            if not indices:
                continue
            primitives.append(
                dict(attributes=attrs, indices=acc(np.ravel(indices), "SCALAR", True), material=i)
            )
            mat = dict(
                doubleSided=True,
                name=self.name + ["Canvas", "Leather", "Scanner"][i],
                pbrMetallicRoughness=dict(
                    baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=0.84
                ),
            )
            if not i:
                mat.update(alphaMode="MASK", alphaCutoff=0.25)
            else:
                mat["pbrMetallicRoughness"].pop("baseColorTexture")
            if i == 2:
                mat["emissiveFactor"] = [0.04, 0.76, 0.61]
            materials.append(mat)
        # Small seamless waxed canvas grain for secondary equipment.
        rng = np.random.default_rng(31)
        weave = np.clip(rng.normal(213, 20, (256, 256)), 0, 255).astype("uint8")
        weave[::3] = weave[::3] * 0.86
        swatch = io.BytesIO()
        Image.fromarray(weave).convert("RGB").save(swatch, format="PNG")
        materials[1]["pbrMetallicRoughness"]["baseColorTexture"] = {"index": 1}
        rig = self.rig
        count = len(rig.nodes)
        inverse = np.tile(np.eye(4), (count, 1, 1))
        inverse[:, 3, :3] = -np.array(rig.rest)
        skin = dict(
            joints=list(range(count)),
            skeleton=0,
            inverseBindMatrices=acc(inverse.reshape(count, 16), "MAT4"),
        )
        for clip, duration in [
            ("idle_breathing", 4),
            ("idle_look", 3.2),
            ("walk", 0.8),
            ("talk_gesture", 2.4),
        ]:
            times = np.linspace(0, duration, round(duration * (60 if clip == "walk" else 30)) + 1)
            timeline = acc(times, "SCALAR")
            poses, hips = zip(*(rig.pose(clip, t / duration, duration) for t in times))
            channels, samplers = [], []

            def channel(j, path, values):
                channels.append(dict(sampler=len(samplers), target=dict(node=j, path=path)))
                samplers.append(
                    dict(input=timeline, output=acc(values, "VEC4" if path == "rotation" else "VEC3"))
                )

            channel(0, "translation", hips)
            for label in poses[0]:
                angles = [p[label] for p in poses]
                channel(
                    rig.joints[label],
                    "rotation",
                    Rotation.from_euler("xyz", angles, degrees=True).as_quat(),
                )
            animations.append(dict(name=clip, channels=channels, samplers=samplers))

        doc = dict(
            asset=dict(version="2.0", generator="GENESIS cast"),
            scene=0,
            scenes=[dict(nodes=[0, count])],
            nodes=rig.nodes + [dict(name=self.name, mesh=0, skin=0)],
            meshes=[dict(primitives=primitives)],
            skins=[skin],
            animations=animations,
            materials=materials,
            images=[
                dict(name="field", mimeType="image/png", bufferView=view(self.texture)),
                dict(name="gear", mimeType="image/png", bufferView=view(swatch.getvalue())),
            ],
            textures=[dict(source=0, sampler=0), dict(source=1, sampler=0)],
            samplers=[dict(magFilter=9729, minFilter=9987)],
            bufferViews=views,
            accessors=accessors,
            buffers=[dict(byteLength=len(data))],
        )
        header = json.dumps(doc, separators=(",", ":")).encode()
        header += b" " * (-len(header) % 4)
        path = OUT / f"npc_{self.name}.glb"
        with path.open("wb") as f:
            f.write(
                struct.pack("<4sIII4s", b"glTF", 2, len(header) + len(data) + 28, len(header), b"JSON")
            )
            f.write(header)
            f.write(struct.pack("<I4s", len(data), b"BIN\0"))
            f.write(data)


if __name__ == "__main__":
    prepare()
    for character in CAST:
        Model(character).export()
