"""Generate coherent PBR-ready retro albedo, normal, and alpha-cutout textures for GENESIS."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def save_png(arr: np.ndarray, name: str, mode: str = "RGB") -> None:
    arr_u8 = np.clip(arr, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr_u8, mode=mode)
    img.save(OUT_DIR / name)
    print(f"Tex: {name} ({img.size[0]}x{img.size[1]} {mode})")


def save_normal_from_height(height: np.ndarray, name: str, strength: float = 2.4) -> None:
    # Tileable central-difference Sobel normal map
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / norm) * 0.5 + 0.5, (ny / norm) * 0.5 + 0.5, (nz / norm) * 0.5 + 0.5], axis=-1) * 255.0
    save_png(rgb, name, mode="RGB")


def smooth_tile(h: int, w: int, seed: int, octaves: list[tuple[int, float]]) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    for freq, wt in octaves:
        phase_x = rng.uniform(0, 2 * np.pi)
        phase_y = rng.uniform(0, 2 * np.pi)
        # Smooth periodic trigonometric + jittered noise field (zero square grid artifacts)
        wave = (
            np.sin(2 * np.pi * freq * xx / w + phase_x + 0.6 * np.cos(2 * np.pi * freq * yy / h))
            * np.cos(2 * np.pi * freq * yy / h + phase_y + 0.6 * np.sin(2 * np.pi * freq * xx / w))
        )
        grid = rng.random((max(2, freq * 2), max(2, freq * 2)), dtype=np.float32)
        pil_g = Image.fromarray((grid * 255).astype(np.uint8)).resize((w, h), resample=Image.BILINEAR)
        interp = np.array(pil_g, dtype=np.float32) / 255.0
        acc += (0.45 * (wave * 0.5 + 0.5) + 0.55 * interp) * wt
    total_w = sum(wt for _, wt in octaves)
    return acc / max(1e-5, total_w)


def gen_concrete_and_damaged() -> None:
    h, w = 128, 128
    n = smooth_tile(h, w, 101, [(2, 0.45), (5, 0.30), (12, 0.15), (28, 0.10)])
    height = n.copy()
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 68 + n * 34
    base[..., 1] = 72 + n * 34
    base[..., 2] = 75 + n * 32

    for pos in (0, 64):
        base[pos:pos + 2, :, :] *= 0.48
        base[:, pos:pos + 2, :] *= 0.48
        height[pos:pos + 2, :] -= 0.28
        height[:, pos:pos + 2] -= 0.28

    for hy in (16, 48, 80, 112):
        for hx in (16, 48, 80, 112):
            base[hy:hy + 2, hx:hx + 2, :] *= 0.42
            height[hy:hy + 2, hx:hx + 2] -= 0.35

    y_grad = np.linspace(0.0, 1.0, h)[:, None]
    streak = smooth_tile(h, w, 102, [(3, 0.6), (9, 0.4)])
    grime = (y_grad ** 1.7) * (0.35 + 0.65 * streak)
    base[..., 0] -= grime * 22
    base[..., 1] += grime * 5
    base[..., 2] -= grime * 24

    for i in range(20, 96):
        cx = int(42 + np.sin(i * 0.16) * 5 + (i - 20) * 0.3) % w
        base[i, cx:min(w, cx + 2), :] *= 0.45
        height[i, cx:min(w, cx + 2)] -= 0.4

    save_png(np.round(base / 4.0) * 4.0, "concrete_wall.png")
    save_normal_from_height(height, "concrete_wall_n.png", strength=2.6)

    # Damaged spalled concrete
    n2 = smooth_tile(h, w, 112, [(3, 0.5), (7, 0.35), (16, 0.15)])
    dmg = base.copy()
    dmg_h = height.copy()
    spall = n2 > 0.60
    dmg[spall, 0] = 38 + n[spall] * 20
    dmg[spall, 1] = 35 + n[spall] * 18
    dmg[spall, 2] = 35 + n[spall] * 18
    dmg_h[spall] -= 0.45
    for rx in (44, 62, 82):
        mask = spall & (np.abs(np.arange(w)[None, :] - rx) <= 1)
        dmg[mask] = [115, 58, 36]
        dmg_h[mask] += 0.25
    save_png(np.round(dmg / 4.0) * 4.0, "concrete_damaged.png")
    save_normal_from_height(dmg_h, "concrete_damaged_n.png", strength=3.0)


def gen_metals() -> None:
    h, w = 128, 128
    n = smooth_tile(h, w, 202, [(3, 0.4), (8, 0.35), (20, 0.25)])
    # Industrial floor grating
    fl = np.zeros((h, w, 3), dtype=np.float32)
    fl[..., 0] = 36 + n * 20
    fl[..., 1] = 42 + n * 22
    fl[..., 2] = 48 + n * 24
    fl_h = n * 0.25
    for p in (0, 64):
        fl[p:p + 2, :, :] *= 0.4
        fl[:, p:p + 2, :] *= 0.4
        fl_h[p:p + 2, :] -= 0.3
        fl_h[:, p:p + 2] -= 0.3
    for y in range(6, 124, 8):
        for x in range(6, 124, 8):
            if (x % 64 > 4) and (y % 64 > 4):
                fl[y:y + 3, x:x + 2, :] *= 0.58
                fl_h[y:y + 3, x:x + 2] -= 0.35
    oil = np.clip((n - 0.62) * 2.8, 0.0, 1.0)
    fl[..., 0] = fl[..., 0] * (1 - oil * 0.5) + 74 * oil * 0.5
    fl[..., 1] = fl[..., 1] * (1 - oil * 0.5) + 46 * oil * 0.5
    save_png(np.round(fl / 4.0) * 4.0, "metal_floor.png")
    save_normal_from_height(fl_h, "metal_floor_n.png", strength=2.8)

    # Painted chipped institutional metal
    n_chip = smooth_tile(h, w, 222, [(3, 0.45), (9, 0.35), (20, 0.20)])
    pm = np.zeros((h, w, 3), dtype=np.float32)
    pm[..., 0] = 56 + n * 18
    pm[..., 1] = 68 + n * 20
    pm[..., 2] = 64 + n * 18
    pm_h = n * 0.2
    chip = n_chip > 0.65
    pm[chip] = [78, 52, 42]
    pm_h[chip] -= 0.18
    pm[0:2, :, :] *= 0.5
    pm[:, 0:2, :] *= 0.5
    for rx in (8, 56, 72, 120):
        for ry in (8, 120):
            pm[ry:ry + 2, rx:rx + 2, :] += 22
            pm_h[ry:ry + 2, rx:rx + 2] += 0.25
    save_png(np.round(pm / 4.0) * 4.0, "painted_metal.png")
    save_normal_from_height(pm_h, "painted_metal_n.png", strength=2.2)

    # Rusted steel hull
    rh = np.zeros((h, w, 3), dtype=np.float32)
    rh[..., 0] = 50 + n * 24
    rh[..., 1] = 58 + n * 22
    rh[..., 2] = 62 + n * 20
    rust = np.clip((n_chip - 0.52) * 3.0, 0.0, 1.0)
    rh[..., 0] = rh[..., 0] * (1 - rust) + 122 * rust
    rh[..., 1] = rh[..., 1] * (1 - rust) + 60 * rust
    rh[..., 2] = rh[..., 2] * (1 - rust) + 38 * rust
    rh[0:2, :, :] *= 0.5
    rh[:, 0:2, :] *= 0.5
    save_png(np.round(rh / 4.0) * 4.0, "rusted_hull.png")
    save_normal_from_height(n * 0.4 + rust * 0.35, "rusted_hull_n.png", strength=2.4)


def gen_terrain_layers() -> None:
    h, w = 128, 128
    # 1. Lush forest moss & grass (smooth organic variation, NO checkerboard)
    n1 = smooth_tile(h, w, 401, [(2, 0.45), (5, 0.30), (11, 0.15), (24, 0.10)])
    n2 = smooth_tile(h, w, 402, [(4, 0.4), (10, 0.35), (22, 0.25)])
    moss = np.zeros((h, w, 3), dtype=np.float32)
    moss[..., 0] = 44 + n1 * 26 + (n2 - 0.5) * 14
    moss[..., 1] = 74 + n1 * 34 + (n2 - 0.5) * 18
    moss[..., 2] = 36 + n1 * 18 + (n2 - 0.5) * 10
    save_png(np.round(moss / 3.0) * 3.0, "moss_ground.png")
    save_normal_from_height(n1 * 0.6 + n2 * 0.4, "moss_ground_n.png", strength=2.2)

    # 2. Forest soil & humus under canopy
    n3 = smooth_tile(h, w, 415, [(3, 0.45), (8, 0.35), (18, 0.20)])
    soil = np.zeros((h, w, 3), dtype=np.float32)
    soil[..., 0] = 56 + n3 * 28
    soil[..., 1] = 44 + n3 * 22
    soil[..., 2] = 31 + n3 * 16
    twigs = n2 > 0.78
    soil[twigs] += [16, 12, 6]
    save_png(np.round(soil / 3.0) * 3.0, "forest_soil.png")
    save_normal_from_height(n3, "forest_soil_n.png", strength=2.6)

    # 3. Gravel & wet mud (stream banks / trail wear)
    n4 = smooth_tile(h, w, 430, [(5, 0.35), (12, 0.35), (26, 0.30)])
    grav = np.zeros((h, w, 3), dtype=np.float32)
    grav[..., 0] = 68 + n4 * 32
    grav[..., 1] = 63 + n4 * 28
    grav[..., 2] = 54 + n4 * 24
    pebs = n4 > 0.72
    grav[pebs] += 18
    save_png(np.round(grav / 3.0) * 3.0, "gravel_mud.png")
    save_normal_from_height(n4, "gravel_mud_n.png", strength=3.0)

    # 4. Cliff rock strata
    n5 = smooth_tile(h, w, 480, [(3, 0.45), (8, 0.35), (18, 0.20)])
    yy = np.linspace(0, 1, h)[:, None]
    strata = np.sin(yy * 10 * np.pi + n5 * 2.8) * 0.5 + 0.5
    rh = 0.55 * n5 + 0.45 * strata
    rock = np.zeros((h, w, 3), dtype=np.float32)
    rock[..., 0] = 52 + rh * 42
    rock[..., 1] = 56 + rh * 42
    rock[..., 2] = 58 + rh * 40
    lichen = (n2 > 0.72) & (n5 > 0.55)
    rock[lichen] = [66, 88, 56]
    save_png(np.round(rock / 3.0) * 3.0, "cliff_rock.png")
    save_normal_from_height(rh, "cliff_rock_n.png", strength=3.4)

    # 5. Ancient cracked stone road / flagstones
    sp = np.zeros((h, w, 3), dtype=np.float32)
    sp[..., 0] = 86 + n1 * 26
    sp[..., 1] = 90 + n1 * 24
    sp[..., 2] = 82 + n1 * 22
    sp_h = n1 * 0.4 + 0.5
    for y in (0, 42, 86):
        sp[y:y + 3, :, :] = [48, 70, 40]
        sp_h[y:y + 3, :] = 0.1
    for x in (0, 64):
        sp[0:42, x:x + 3, :] = [48, 70, 40]
        sp[86:128, x:x + 3, :] = [48, 70, 40]
        sp_h[0:42, x:x + 3] = 0.1
        sp_h[86:128, x:x + 3] = 0.1
    for x in (32, 96):
        sp[42:86, x:x + 3, :] = [48, 70, 40]
        sp_h[42:86, x:x + 3] = 0.1
    save_png(np.round(sp / 4.0) * 4.0, "stone_path.png")
    save_normal_from_height(sp_h, "stone_path_n.png", strength=3.0)


def gen_barks_and_tech() -> None:
    h, w = 128, 128
    n = smooth_tile(h, w, 505, [(4, 0.4), (10, 0.35), (22, 0.25)])
    xx = np.linspace(0, 1, w)[None, :]
    furrow = np.sin(xx * 16 * np.pi + n * 2.2) * 0.5 + 0.5
    bh = 0.5 * furrow + 0.5 * n

    bark = np.zeros((h, w, 3), dtype=np.float32)
    bark[..., 0] = 44 + bh * 40
    bark[..., 1] = 32 + bh * 30
    bark[..., 2] = 24 + bh * 20
    lichen = (n > 0.74) & (furrow < 0.45)
    bark[lichen] = [52, 80, 46]
    save_png(bark, "bark_pine.png")
    save_normal_from_height(bh, "bark_pine_n.png", strength=3.2)

    oak = np.zeros((h, w, 3), dtype=np.float32)
    oak[..., 0] = 52 + bh * 32
    oak[..., 1] = 48 + bh * 30
    oak[..., 2] = 42 + bh * 26
    save_png(oak, "bark_hardwood.png")
    save_normal_from_height(bh, "bark_hardwood_n.png", strength=3.0)

    # Monolith precision stone
    ms = np.zeros((h, w, 3), dtype=np.float32)
    ms[..., 0] = 32 + n * 22
    ms[..., 1] = 37 + n * 24
    ms[..., 2] = 42 + n * 26
    ms_h = n * 0.35
    for y in (24, 64, 104):
        ms[y:y + 2, 10:118, :] += 16
        ms_h[y:y + 2, 10:118] -= 0.3
    save_png(ms, "monolith_stone.png")
    save_normal_from_height(ms_h, "monolith_stone_n.png", strength=2.6)


def gen_foliage_cutouts() -> None:
    rng = np.random.default_rng(808)

    # 1. Pine bough spray (128x128 RGBA) — twig + radiating dark-to-olive needle fans
    img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Central woody stem + side twigs
    d.line([(64, 126), (64, 18)], fill=(58, 42, 30, 255), width=4)
    for ty in (100, 78, 56, 36):
        span = int((ty / 128.0) * 42) + 12
        d.line([(64, ty), (64 - span, ty - 18)], fill=(58, 42, 30, 255), width=3)
        d.line([(64, ty), (64 + span, ty - 18)], fill=(58, 42, 30, 255), width=3)
    # Dense needles along stems
    for _ in range(420):
        sy = int(rng.integers(14, 118))
        max_w = int(14 + (sy / 120.0) * 48)
        sx = int(64 + rng.integers(-max_w, max_w + 1))
        ang = rng.uniform(-1.1, 1.1) + (0.6 if sx > 64 else -0.6)
        length = rng.uniform(10, 22)
        ex = int(np.clip(sx + np.sin(ang) * length, 2, 125))
        ey = int(np.clip(sy - np.cos(ang) * length, 2, 125))
        shade = rng.uniform(0.75, 1.2)
        col = (int(32 * shade), int(rng.integers(64, 104) * shade), int(34 * shade), 255)
        d.line([(sx, sy), (ex, ey)], fill=col, width=int(rng.integers(2, 4)))
    save_png(np.array(img), "bough_pine.png", mode="RGBA")

    # 2. Broadleaf branch cluster (128x128 RGBA)
    img2 = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(img2)
    d2.line([(64, 126), (60, 28)], fill=(56, 44, 32, 255), width=4)
    d2.line([(62, 86), (22, 48)], fill=(56, 44, 32, 255), width=3)
    d2.line([(62, 74), (104, 42)], fill=(56, 44, 32, 255), width=3)
    for _ in range(110):
        cx = int(rng.integers(18, 110))
        cy = int(rng.integers(16, 108))
        if (cx - 64) ** 2 + (cy - 58) ** 2 > 54 ** 2:
            continue
        rx = int(rng.integers(6, 12))
        ry = int(rng.integers(5, 10))
        c = (
            int(rng.integers(38, 72)),
            int(rng.integers(76, 124)),
            int(rng.integers(32, 56)),
            255,
        )
        d2.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)
    save_png(np.array(img2), "bough_broadleaf.png", mode="RGBA")

    # 3. Fern frond (64x64 RGBA)
    img3 = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d3 = ImageDraw.Draw(img3)
    d3.line([(32, 63), (32, 6)], fill=(44, 72, 34, 255), width=2)
    for fy in range(10, 58, 5):
        span = int((fy / 60.0) * 24) + 4
        col = (int(38 + fy * 0.2), int(86 + fy * 0.4), int(36 + fy * 0.15), 255)
        d3.polygon([(32, fy), (32 - span, fy - 4), (32 - span + 3, fy + 2)], fill=col)
        d3.polygon([(32, fy), (32 + span, fy - 4), (32 + span - 3, fy + 2)], fill=col)
    save_png(np.array(img3), "fern_frond.png", mode="RGBA")

    # 4. Wild grass & wildflower grass (64x64 RGBA)
    for fname, with_flowers in [("grass_tuft.png", False), ("grass_wildflower.png", True)]:
        gimg = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        gd = ImageDraw.Draw(gimg)
        for _ in range(30):
            bx = int(rng.integers(8, 56))
            tx = int(np.clip(bx + rng.integers(-14, 15), 2, 61))
            ty = int(rng.integers(6, 36))
            w_b = int(rng.integers(1, 3))
            col = (int(rng.integers(42, 74)), int(rng.integers(82, 134)), int(rng.integers(34, 58)), 255)
            gd.polygon([(bx - w_b, 63), (bx + w_b, 63), (tx, ty)], fill=col)
            if with_flowers and rng.random() < 0.22:
                fcol = (228, 206, 132, 255) if rng.random() < 0.6 else (188, 178, 224, 255)
                gd.ellipse([tx - 2, ty - 2, tx + 2, ty + 2], fill=fcol)
        arr = np.array(gimg, dtype=np.float32)
        arr[..., :3] *= np.linspace(0.55, 1.0, 64)[:, None, None][::-1]
        save_png(arr, fname, mode="RGBA")


def gen_signs_and_emissives() -> None:
    # Hazard stripe
    h, w = 64, 64
    yy, xx = np.mgrid[0:h, 0:w]
    stripe = ((xx + yy) // 10) % 2 == 0
    hz = np.zeros((h, w, 3), dtype=np.float32)
    hz[stripe] = [188, 126, 32]
    hz[~stripe] = [32, 34, 36]
    save_png(hz, "hazard_stripe.png")

    # Warning sign
    img = Image.new("RGB", (64, 64), (42, 46, 48))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, 61, 61], outline=(185, 130, 38), width=2)
    d.rectangle([4, 4, 59, 16], fill=(185, 130, 38))
    d.polygon([(32, 22), (18, 46), (46, 46)], fill=(205, 145, 40), outline=(25, 25, 25))
    d.rectangle([30, 29, 33, 39], fill=(25, 25, 25))
    d.rectangle([30, 41, 33, 43], fill=(25, 25, 25))
    d.rectangle([12, 51, 52, 53], fill=(175, 185, 180))
    d.rectangle([18, 56, 46, 58], fill=(135, 145, 140))
    save_png(np.array(img), "warning_sign.png")

    # Emissives
    cyan = np.zeros((32, 32, 3), dtype=np.float32)
    cyan[..., 0] = 38
    cyan[..., 1] = 205
    cyan[..., 2] = 188
    save_png(cyan, "emissive_cyan.png")

    amber = np.zeros((32, 32, 3), dtype=np.float32)
    amber[..., 0] = 232
    amber[..., 1] = 138
    amber[..., 2] = 38
    save_png(amber, "emissive_amber.png")


def gen_decals_water_and_impostor() -> None:
    rng = np.random.default_rng(909)
    # 1. Smooth periodic multi-wave water normal map (zero high-freq static)
    yy_w, xx_w = np.mgrid[0:128, 0:128]
    u = 2.0 * np.pi * xx_w / 128.0
    v = 2.0 * np.pi * yy_w / 128.0
    wh = (
        0.48 * np.sin(2.0 * u + np.cos(v)) * np.cos(2.0 * v + np.sin(u))
        + 0.32 * np.sin(4.0 * u - 3.0 * v + 0.7)
        + 0.20 * np.cos(5.0 * u + 4.0 * v + 1.4)
    ) * 0.5 + 0.5
    save_normal_from_height(wh, "water_normal.png", strength=0.95)

    # 2. Micro detail normal map for terrain/stone (64x64)
    dh = smooth_tile(64, 64, 911, [(6, 0.5), (14, 0.5)])
    save_normal_from_height(dh, "detail_noise_n.png", strength=1.5)

    # 3. Decals (128x128 RGBA)
    yy, xx = np.mgrid[0:128, 0:128]
    rad = np.sqrt(((xx - 64) / 58.0) ** 2 + ((yy - 64) / 58.0) ** 2)
    n_dec = smooth_tile(128, 128, 912, [(3, 0.5), (8, 0.35), (18, 0.15)])

    # Scorch / oil spill decal
    oil_alpha = np.clip((1.0 - rad + (n_dec - 0.5) * 0.45) * 2.2, 0.0, 1.0) * 215.0
    oil = np.zeros((128, 128, 4), dtype=np.float32)
    oil[..., 0] = 22 + n_dec * 14
    oil[..., 1] = 18 + n_dec * 12
    oil[..., 2] = 16 + n_dec * 10
    oil[..., 3] = oil_alpha
    save_png(oil, "decal_oil_scorch.png", mode="RGBA")

    # Moss / grime crack decal
    moss_alpha = np.clip((1.0 - rad * 1.05 + (n_dec - 0.45) * 0.55) * 2.0, 0.0, 1.0) * 220.0
    mdec = np.zeros((128, 128, 4), dtype=np.float32)
    mdec[..., 0] = 36 + n_dec * 24
    mdec[..., 1] = 66 + n_dec * 34
    mdec[..., 2] = 30 + n_dec * 16
    mdec[..., 3] = moss_alpha
    save_png(mdec, "decal_moss_patch.png", mode="RGBA")

    # 4. Distant tree billboard impostor (64x96 RGBA)
    imp = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
    idraw = ImageDraw.Draw(imp)
    idraw.rectangle([29, 64, 34, 95], fill=(42, 32, 24, 255))
    tiers = [(26, 20, 10), (34, 34, 16), (44, 52, 22), (56, 70, 26)]
    for cy, bot_y, hw in tiers:
        idraw.polygon([(32, cy - 16), (32 - hw, bot_y), (32 + hw, bot_y)], fill=(30, 56, 32, 255))
    for _ in range(180):
        px = int(rng.integers(8, 56))
        py = int(rng.integers(10, 72))
        if imp.getpixel((px, py))[3] > 0:
            shade = rng.uniform(0.7, 1.25)
            idraw.point((px, py), fill=(int(34 * shade), int(64 * shade), int(34 * shade), 255))
    save_png(np.array(imp), "tree_impostor.png", mode="RGBA")


if __name__ == "__main__":
    gen_concrete_and_damaged()
    gen_metals()
    gen_terrain_layers()
    gen_barks_and_tech()
    gen_foliage_cutouts()
    gen_signs_and_emissives()
    gen_decals_water_and_impostor()
