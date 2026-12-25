"""Generate authored 1024x1024 PBR texture sets (Albedo, Roughness, Metallic, Normal, Emissive)
for the Batch B Quality Benchmark assets: Service Pistol, First-Person Arms, and Lyra."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "textures" / "benchmark"
OUT_DIR.mkdir(parents=True, exist_ok=True)
SIZE = 1024


def fbm_noise(h: int, w: int, seed: int = 1, scales: tuple[int, ...] = (4, 12, 32, 96)) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 0.5
    total_amp = 0.0
    for s in scales:
        gh = max(2, h // s)
        gw = max(2, w // s)
        grid = rng.uniform(-1.0, 1.0, (gh, gw)).astype(np.float32)
        up = np.array(
            Image.fromarray(((grid * 0.5 + 0.5) * 255).astype(np.uint8)).resize((w, h), Image.Resampling.BILINEAR),
            dtype=np.float32,
        ) / 255.0 * 2.0 - 1.0
        acc += up * amp
        total_amp += amp
        amp *= 0.55
    return acc / max(1e-5, total_amp)


def height_to_normal(height_arr: np.ndarray, strength: float = 2.4) -> Image.Image:
    h = height_arr.astype(np.float32) / 255.0
    dx = np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
    dy = np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    r = np.clip((nx / norm * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    g = np.clip((ny / norm * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    b = np.clip((nz / norm * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(np.stack([r, g, b], axis=-1), mode="RGB")


def save_pbr_set(
    prefix: str,
    albedo: Image.Image,
    roughness: Image.Image,
    metallic: Image.Image,
    height: Image.Image,
    emissive: Image.Image,
    normal_strength: float = 2.4,
) -> None:
    rough_arr = np.array(roughness.convert("L"), dtype=np.uint8)
    metal_arr = np.array(metallic.convert("L"), dtype=np.uint8)
    ao_arr = np.full_like(rough_arr, 255)
    Image.fromarray(np.stack([ao_arr, rough_arr, metal_arr], axis=-1), mode="RGB").save(OUT_DIR / f"{prefix}_orm.png")
    albedo.save(OUT_DIR / f"{prefix}_albedo.png")
    roughness.convert("L").save(OUT_DIR / f"{prefix}_roughness.png")
    metallic.convert("L").save(OUT_DIR / f"{prefix}_metallic.png")
    height_to_normal(np.array(height.convert("L")), normal_strength).save(OUT_DIR / f"{prefix}_normal.png")
    emissive.save(OUT_DIR / f"{prefix}_emissive.png")
    print(f"Saved PBR set -> {prefix}_*.png ({SIZE}x{SIZE})")


def build_pistol_textures() -> None:
    rng = np.random.default_rng(401)
    alb = Image.new("RGB", (SIZE, SIZE), (38, 42, 46))
    rgh = Image.new("L", (SIZE, SIZE), 120)
    mtl = Image.new("L", (SIZE, SIZE), 185)
    hgt = Image.new("L", (SIZE, SIZE), 128)
    ems = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))

    da = ImageDraw.Draw(alb)
    dr = ImageDraw.Draw(rgh)
    dm = ImageDraw.Draw(mtl)
    dh = ImageDraw.Draw(hgt)
    de = ImageDraw.Draw(ems)

    # 1. Slide sides [0, 0, 1024, 340]: brushed gunmetal graphite, chamfer edge wear, G-SEC // 09 markings
    da.rectangle([0, 0, 1024, 340], fill=(74, 82, 88))
    dr.rectangle([0, 0, 1024, 340], fill=122)
    dm.rectangle([0, 0, 1024, 340], fill=152)
    # Brushed horizontal grain
    grain = (rng.normal(0, 5, (340, 1024)) + np.sin(np.arange(340)[:, None] * 0.65) * 4).astype(np.int16)
    arr = np.array(alb, dtype=np.int16)
    arr[0:340, :, :] = np.clip(arr[0:340, :, :] + grain[:, :, None], 0, 255)
    alb = Image.fromarray(arr.astype(np.uint8))
    da = ImageDraw.Draw(alb)

    # Top chamfer edge wear & muzzle scuffing
    da.rectangle([0, 28, 1024, 42], fill=(138, 146, 152))
    da.rectangle([860, 0, 1024, 340], fill=(86, 94, 100))
    dr.rectangle([0, 28, 1024, 42], fill=72)
    # Stenciled manufacturer markings & Genesis teal micro stripe
    da.rectangle([380, 125, 680, 133], fill=(192, 202, 196))
    da.text((385, 146), "GENESIS // G-SEC 09", fill=(212, 220, 214))
    da.rectangle([380, 184, 444, 196], fill=(104, 192, 170))
    # Oil grime & micro scratches
    for _ in range(90):
        sx = int(rng.integers(20, 1000))
        sy = int(rng.integers(15, 325))
        sl = int(rng.integers(14, 55))
        da.line([sx, sy, sx + sl, sy + int(rng.integers(-3, 4))], fill=(92, 98, 104), width=1)
        dh.line([sx, sy, sx + sl, sy], fill=115, width=1)

    # 2. Slide top & tritium sights [0, 340, 1024, 520]
    da.rectangle([0, 340, 1024, 520], fill=(35, 39, 43))
    dr.rectangle([0, 340, 1024, 520], fill=135)
    dm.rectangle([0, 340, 1024, 520], fill=190)
    # Anti-glare serrations on top strip
    for y in range(360, 500, 8):
        dh.line([60, y, 960, y], fill=110, width=2)
    # Tritium glow swatch [780..1024, 340..520]
    da.rectangle([780, 340, 1024, 520], fill=(121, 218, 194))
    de.rectangle([780, 340, 1024, 520], fill=(115, 225, 200))
    dr.rectangle([780, 340, 1024, 520], fill=50)
    dm.rectangle([780, 340, 1024, 520], fill=10)

    # 3. Lower Polymer Frame [0, 520, 620, 820]
    da.rectangle([0, 520, 620, 820], fill=(34, 38, 41))
    dr.rectangle([0, 520, 620, 820], fill=172)
    dm.rectangle([0, 520, 620, 820], fill=40)
    p_noise = rng.integers(-6, 7, (300, 620), dtype=np.int16)
    arr = np.array(alb, dtype=np.int16)
    arr[520:820, 0:620, :] = np.clip(arr[520:820, 0:620, :] + p_noise[:, :, None], 0, 255)
    alb = Image.fromarray(arr.astype(np.uint8))
    da = ImageDraw.Draw(alb)
    da.text((230, 546), "V04 // S-017", fill=(138, 148, 142))
    # Rail wear
    for rx in range(60, 260, 48):
        da.rectangle([rx, 740, rx + 26, 790], fill=(52, 57, 60))
        dh.rectangle([rx, 740, rx + 26, 790], fill=95)

    # 4. Textured Diamond-Checkered Grip Panels [620, 520, 1024, 820] — clipped strictly inside grip box!
    da.rectangle([620, 520, 1024, 820], fill=(74, 56, 42))
    dr.rectangle([620, 520, 1024, 820], fill=198)
    dm.rectangle([620, 520, 1024, 820], fill=16)
    da.rectangle([646, 546, 998, 794], outline=(42, 32, 24), width=8)
    for k in range(-230, 350, 18):
        x_a = max(652, 656 + k)
        x_b = min(992, 656 + k + 230)
        if x_b > x_a:
            y_a1 = 556 + (x_a - (656 + k))
            y_b1 = 556 + (x_b - (656 + k))
            da.line([x_a, y_a1, x_b, y_b1], fill=(48, 36, 28), width=2)
            dh.line([x_a, y_a1, x_b, y_b1], fill=92, width=2)
            y_a2 = 784 - (x_a - (656 + k))
            y_b2 = 784 - (x_b - (656 + k))
            da.line([x_a, y_a2, x_b, y_b2], fill=(48, 36, 28), width=2)
            dh.line([x_a, y_a2, x_b, y_b2], fill=92, width=2)
    # Hex grip screws
    for sy in (585, 755):
        da.ellipse([802, sy - 16, 834, sy + 16], fill=(96, 102, 106), outline=(28, 30, 32), width=3)
        dh.ellipse([806, sy - 12, 830, sy + 12], fill=160)

    # 5. Satin Steel Barrel, Trigger, Hammer & Blued Mag [0, 820, 1024, 1024]
    da.rectangle([0, 820, 540, 1024], fill=(128, 134, 140))
    dr.rectangle([0, 820, 540, 1024], fill=72)
    dm.rectangle([0, 820, 540, 1024], fill=232)
    # Magazine blued steel + witness holes
    da.rectangle([540, 820, 1024, 1024], fill=(48, 52, 56))
    dr.rectangle([540, 820, 1024, 1024], fill=115)
    dm.rectangle([540, 820, 1024, 1024], fill=195)
    for wx in range(620, 960, 48):
        da.ellipse([wx, 900, wx + 18, 918], fill=(158, 132, 82), outline=(22, 24, 26), width=2)

    save_pbr_set("pistol", alb, rgh, mtl, hgt, ems, normal_strength=2.2)


def build_fp_arms_textures() -> None:
    rng = np.random.default_rng(402)
    alb = Image.new("RGB", (SIZE, SIZE), (44, 51, 46))
    rgh = Image.new("L", (SIZE, SIZE), 192)
    mtl = Image.new("L", (SIZE, SIZE), 25)
    hgt = Image.new("L", (SIZE, SIZE), 128)
    ems = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))

    da = ImageDraw.Draw(alb)
    dr = ImageDraw.Draw(rgh)
    dm = ImageDraw.Draw(mtl)
    dh = ImageDraw.Draw(hgt)
    de = ImageDraw.Draw(ems)

    # 1. Armored Forearm Suit Sleeves [0, 0, 1024, 380]
    da.rectangle([0, 0, 1024, 380], fill=(46, 54, 48))
    arr = np.array(alb, dtype=np.int16)
    weave = (((np.arange(380)[:, None] // 4 + np.arange(1024)[None, :] // 4) % 2) * 8 - 4).astype(np.int16)
    arr[0:380, :, :] = np.clip(arr[0:380, :, :] + weave[:, :, None] + rng.integers(-6, 7, (380, 1024, 1)), 0, 255)
    alb = Image.fromarray(arr.astype(np.uint8))
    da = ImageDraw.Draw(alb)
    # Padded armored forearm rib seams & cuff
    for rx in range(80, 960, 110):
        da.line([rx, 20, rx, 360], fill=(28, 33, 30), width=5)
        dh.line([rx, 20, rx, 360], fill=92, width=5)
        da.line([rx + 6, 20, rx + 6, 360], fill=(64, 74, 66), width=2)
    # Left wrist telemetry strip & G-017 marking [680..940, 100..260]
    da.rectangle([690, 110, 910, 250], fill=(26, 30, 32), outline=(85, 96, 90), width=4)
    dr.rectangle([690, 110, 910, 250], fill=75)
    dm.rectangle([690, 110, 910, 250], fill=180)
    da.rectangle([715, 145, 840, 162], fill=(121, 201, 181))
    de.rectangle([715, 145, 840, 162], fill=(95, 175, 155))
    da.text((715, 185), "G-017 // SUIT", fill=(185, 198, 190))

    # 2. Worn Brown Leather Glove Palm & Straps [0, 380, 620, 740]
    da.rectangle([0, 380, 620, 740], fill=(82, 60, 44))
    dr.rectangle([0, 380, 620, 740], fill=182)
    dm.rectangle([0, 380, 620, 740], fill=12)
    for _ in range(180):
        px = int(rng.integers(10, 610))
        py = int(rng.integers(390, 730))
        da.line([px, py, px + int(rng.integers(-22, 22)), py + int(rng.integers(-12, 12))], fill=(62, 44, 32), width=2)
        dh.line([px, py, px + 10, py + 4], fill=112, width=1)
    # Stitched wrist strap & metal buckle
    da.rectangle([20, 600, 600, 690], fill=(60, 44, 33), outline=(36, 26, 20), width=4)
    for sx in range(36, 590, 22):
        da.line([sx, 612, sx + 10, 612], fill=(140, 118, 92), width=2)
        da.line([sx, 676, sx + 10, 676], fill=(140, 118, 92), width=2)
    da.rectangle([450, 608, 530, 682], fill=(116, 122, 126), outline=(45, 48, 50), width=4)
    dm.rectangle([450, 608, 530, 682], fill=210)
    dr.rectangle([450, 608, 530, 682], fill=95)

    # 3. Armored Knuckle Plates [620, 380, 1024, 740]
    da.rectangle([620, 380, 1024, 740], fill=(38, 42, 44))
    dr.rectangle([620, 380, 1024, 740], fill=118)
    dm.rectangle([620, 380, 1024, 740], fill=155)
    for kx in range(650, 990, 90):
        da.rectangle([kx, 420, kx + 68, 690], fill=(50, 54, 56), outline=(22, 24, 26), width=4)
        dh.rectangle([kx, 420, kx + 68, 690], fill=165)

    # 4. Fingers & Fingerless Tips [0, 740, 1024, 1024]
    # Wrapped dark tactical finger leather [0, 740, 640, 1024]
    da.rectangle([0, 740, 640, 1024], fill=(64, 52, 42))
    dr.rectangle([0, 740, 640, 1024], fill=185)
    for fy in range(780, 1000, 56):
        da.line([10, fy, 630, fy], fill=(38, 30, 24), width=5)
        dh.line([10, fy, 630, fy], fill=96, width=5)
    # Warm weathered fingertips & nails [640, 740, 1024, 1024]
    da.rectangle([640, 740, 1024, 1024], fill=(148, 108, 84))
    dr.rectangle([640, 740, 1024, 1024], fill=185)
    dm.rectangle([640, 740, 1024, 1024], fill=0)
    # Subtle knuckle dirt & nail ovals
    for nx in range(690, 990, 82):
        da.ellipse([nx, 810, nx + 44, 880], fill=(170, 134, 108), outline=(116, 82, 62), width=3)
        dh.ellipse([nx, 810, nx + 44, 880], fill=145)

    save_pbr_set("fp_arms", alb, rgh, mtl, hgt, ems, normal_strength=2.3)


def build_lyra_textures() -> None:
    n_macro = fbm_noise(SIZE, SIZE, seed=101, scales=(8, 24, 64))
    n_fine = fbm_noise(SIZE, SIZE, seed=202, scales=(2, 6, 16))
    grunge = n_macro * 0.65 + n_fine * 0.35

    alb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    rgh = np.full((SIZE, SIZE), 218.0, dtype=np.float32)
    mtl = np.full((SIZE, SIZE), 8.0, dtype=np.float32)
    hgt = np.full((SIZE, SIZE), 128.0, dtype=np.float32)
    ems = np.zeros((SIZE, SIZE, 3), dtype=np.float32)

    def fill_mottled(y0: int, y1: int, x0: int, x1: int, base_rgb: tuple, dark_rgb: tuple, strength: float = 12.0, rough_val: float = 220.0, metal_val: float = 8.0) -> None:
        g = grunge[y0:y1, x0:x1]
        t = np.clip(g * 0.5 + 0.5, 0.0, 1.0)[:, :, None]
        b = np.array(base_rgb, dtype=np.float32)
        d = np.array(dark_rgb, dtype=np.float32)
        patch = d * (1.0 - t) + b * t + n_fine[y0:y1, x0:x1, None] * strength
        alb[y0:y1, x0:x1] = np.clip(patch, 0, 255)
        rgh[y0:y1, x0:x1] = np.clip(rough_val - g * 18.0, 40, 248)
        mtl[y0:y1, x0:x1] = metal_val
        hgt[y0:y1, x0:x1] = np.clip(128.0 + g * 24.0, 40, 220)

    # 1. Realistic Gritty PS2 Face Atlas [0..512, 0..512]
    fill_mottled(0, 512, 0, 512, (186, 138, 108), (150, 104, 78), strength=8.0, rough_val=198.0, metal_val=0.0)
    face_img = Image.fromarray(alb[0:512, 0:512].astype(np.uint8)).convert("RGBA")
    shad = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ds = ImageDraw.Draw(shad)
    ds.rectangle([0, 0, 512, 115], fill=(95, 62, 46, 85))
    ds.rectangle([0, 395, 512, 512], fill=(74, 46, 34, 175))
    ds.polygon([(0, 160), (110, 180), (130, 420), (0, 450)], fill=(86, 54, 40, 115))
    ds.polygon([(512, 160), (402, 180), (382, 420), (512, 450)], fill=(86, 54, 40, 115))
    # Deep sunken eye-socket shadow recesses
    ds.ellipse([142, 192, 232, 244], fill=(66, 40, 30, 145))
    ds.ellipse([280, 192, 370, 244], fill=(66, 40, 30, 145))
    ds.polygon([(232, 212), (244, 212), (236, 305), (218, 298)], fill=(96, 62, 46, 110))
    ds.polygon([(280, 212), (268, 212), (276, 305), (294, 298)], fill=(96, 62, 46, 110))
    ds.ellipse([136, 265, 206, 330], fill=(112, 72, 54, 85))
    ds.ellipse([306, 265, 376, 330], fill=(112, 72, 54, 85))
    ds.polygon([(248, 206), (264, 206), (262, 286), (250, 286)], fill=(214, 168, 136, 95))
    ds.ellipse([160, 246, 220, 272], fill=(208, 160, 128, 65))
    ds.ellipse([292, 246, 352, 272], fill=(208, 160, 128, 65))
    shad = shad.filter(ImageFilter.GaussianBlur(radius=11))
    face_img = Image.alpha_composite(face_img, shad)

    df = ImageDraw.Draw(face_img)
    # Furrowed realistic brows & narrow almond PS2 eyes (no big cartoon sclera circles!)
    df.polygon([(152, 192), (228, 202), (226, 212), (148, 203)], fill=(36, 26, 20, 235))
    df.polygon([(360, 192), (284, 202), (286, 212), (364, 203)], fill=(36, 26, 20, 235))
    for cx in (190, 322):
        df.polygon([(cx - 24, 218), (cx - 8, 211), (cx + 12, 211), (cx + 24, 219), (cx + 12, 226), (cx - 10, 226)], fill=(204, 198, 188, 240))
        df.ellipse([cx - 9, 211, cx + 9, 226], fill=(74, 48, 30, 250))
        df.ellipse([cx - 4, 214, cx + 4, 223], fill=(20, 16, 14, 255))
        df.point((cx + 2, 215), fill=(235, 235, 230, 220))
        df.line([(cx - 26, 218), (cx - 8, 210), (cx + 12, 210), (cx + 26, 218)], fill=(34, 22, 16, 245), width=4)
        df.line([(cx - 20, 225), (cx + 20, 225)], fill=(96, 62, 46, 145), width=2)
    df.ellipse([239, 290, 249, 298], fill=(82, 50, 38, 190))
    df.ellipse([263, 290, 273, 298], fill=(82, 50, 38, 190))
    df.arc([242, 286, 270, 304], start=10, end=170, fill=(98, 64, 48, 140), width=2)
    df.polygon([(228, 338), (246, 333), (256, 336), (266, 333), (284, 338), (270, 349), (242, 349)], fill=(138, 92, 78, 210))
    df.line([(228, 339), (256, 341), (284, 339)], fill=(76, 44, 36, 220), width=2)
    smudge = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    dsm = ImageDraw.Draw(smudge)
    dsm.ellipse([142, 260, 192, 292], fill=(88, 62, 46, 55))
    smudge = smudge.filter(ImageFilter.GaussianBlur(radius=8))
    face_img = Image.alpha_composite(face_img, smudge)
    alb[0:512, 0:512] = np.array(face_img.convert("RGB"), dtype=np.float32)

    # 2. Neck/Forearm Skin [512..1024, 0..256] & Gritty Layered Hair [512..1024, 256..512]
    fill_mottled(0, 256, 512, 1024, (176, 128, 98), (134, 92, 68), strength=9.0, rough_val=200.0)
    fill_mottled(256, 512, 512, 1024, (44, 31, 22), (22, 15, 11), strength=10.0, rough_val=172.0)
    hair_img = Image.fromarray(alb[256:512, 512:1024].astype(np.uint8))
    dhair = ImageDraw.Draw(hair_img)
    rng = np.random.default_rng(77)
    for hx in range(0, 512, 4):
        shade = int(rng.integers(18, 56))
        dhair.line([(hx, 0), (hx + int(rng.integers(-5, 6)), 255)], fill=(shade + 12, shade + 4, shade), width=2)
        hgt[256:512, 512 + hx] = 148 if shade > 36 else 104
    alb[256:512, 512:1024] = np.array(hair_img, dtype=np.float32)

    # 3. Weathered Ochre-Mustard Field Jacket [0..512, 512..840]
    fill_mottled(512, 840, 0, 512, (152, 112, 42), (96, 68, 22), strength=12.0, rough_val=224.0)
    j_img = Image.fromarray(alb[512:840, 0:512].astype(np.uint8))
    dj = ImageDraw.Draw(j_img)
    for fy in range(25, 310, 46):
        dj.line([(16, fy), (496, fy + int(rng.integers(-18, 18)))], fill=(78, 54, 18), width=3)
        dj.line([(16, fy + 4), (496, fy + 4)], fill=(172, 130, 54), width=2)
        hgt[512 + fy:512 + fy + 3, 16:496] = 88
    for px in (46, 290):
        dj.rectangle([px, 50, px + 148, 180], fill=(138, 100, 36), outline=(66, 46, 16), width=4)
        dj.rectangle([px - 4, 46, px + 152, 84], fill=(158, 118, 46), outline=(66, 46, 16), width=4)
    dj.rectangle([0, 275, 512, 328], fill=(82, 58, 24))
    alb[512:840, 0:512] = np.clip(np.array(j_img, dtype=np.float32) + grunge[512:840, 0:512, None] * 14.0, 0, 255)

    # 4. Mottled Cargo Trousers [512..780], Ribbed Undershirt & Straps [780..1024]
    fill_mottled(512, 840, 512, 780, (48, 52, 44), (24, 27, 22), strength=11.0, rough_val=228.0)
    fill_mottled(512, 840, 780, 1024, (36, 36, 34), (18, 19, 18), strength=8.0, rough_val=214.0)
    for sy in range(516, 836, 8):
        hgt[sy:sy + 2, 780:1024] = 98
        alb[sy, 780:1024] *= 0.84

    # 5. Backpack, Worn Leather Boots & Gloves, Goggles Brass/Glass, Teal Scanner LED
    fill_mottled(840, 1024, 0, 340, (82, 70, 48), (48, 40, 26), strength=11.0, rough_val=222.0)
    fill_mottled(840, 1024, 340, 680, (66, 48, 34), (36, 26, 18), strength=10.0, rough_val=172.0)
    fill_mottled(840, 1024, 680, 860, (124, 110, 76), (76, 66, 46), strength=8.0, rough_val=92.0, metal_val=205.0)
    fill_mottled(840, 1024, 860, 950, (42, 78, 76), (26, 48, 46), strength=4.0, rough_val=34.0, metal_val=25.0)
    alb[840:1024, 950:1024] = np.array([48.0, 148.0, 132.0])
    rgh[840:1024, 950:1024] = 48.0
    ems[840:1024, 950:1024] = np.array([32.0, 118.0, 104.0])

    save_pbr_set(
        "lyra",
        Image.fromarray(np.clip(alb, 0, 255).astype(np.uint8)),
        Image.fromarray(np.clip(rgh, 0, 255).astype(np.uint8)),
        Image.fromarray(np.clip(mtl, 0, 255).astype(np.uint8)),
        Image.fromarray(np.clip(hgt, 0, 255).astype(np.uint8)),
        Image.fromarray(np.clip(ems, 0, 255).astype(np.uint8)),
        normal_strength=2.6,
    )


if __name__ == "__main__":
    build_pistol_textures()
    build_fp_arms_textures()
    build_lyra_textures()
