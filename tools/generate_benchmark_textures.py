"""Generate authored 1024x1024 PBR texture sets (Albedo, Roughness, Metallic, Normal, Emissive)
for the Batch B Quality Benchmark assets: Service Pistol, First-Person Arms, and Lyra."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "textures" / "benchmark"
OUT_DIR.mkdir(parents=True, exist_ok=True)
SIZE = 1024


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
    rng = np.random.default_rng(403)
    alb = Image.new("RGB", (SIZE, SIZE), (42, 48, 44))
    rgh = Image.new("L", (SIZE, SIZE), 205)
    mtl = Image.new("L", (SIZE, SIZE), 10)
    hgt = Image.new("L", (SIZE, SIZE), 128)
    ems = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))

    da = ImageDraw.Draw(alb)
    dr = ImageDraw.Draw(rgh)
    dm = ImageDraw.Draw(mtl)
    dh = ImageDraw.Draw(hgt)
    de = ImageDraw.Draw(ems)

    # 1. Face Atlas [0, 0, 512, 512] — stylized PS2 survivor skin + soft shading + expressive eyes/brows/nose/lips
    da.rectangle([0, 0, 512, 512], fill=(184, 134, 102))
    dr.rectangle([0, 0, 512, 512], fill=194)
    # Soft gradient jaw/chin shadow (no hard cutoff!) + subtle cheek smudge via Gaussian blur layer
    jaw_overlay = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    dj = ImageDraw.Draw(jaw_overlay)
    dj.rectangle([0, 415, 512, 512], fill=(128, 86, 64, 150))
    dj.ellipse([125, 255, 200, 325], fill=(176, 118, 94, 72))
    dj.ellipse([312, 255, 387, 325], fill=(176, 118, 94, 72))
    dj.ellipse([135, 282, 185, 308], fill=(118, 82, 62, 68)) # subtle survivor dirt smudge
    jaw_overlay = jaw_overlay.filter(ImageFilter.GaussianBlur(radius=18))
    base_face = alb.crop((0, 0, 512, 512)).convert("RGBA")
    blended_face = Image.alpha_composite(base_face, jaw_overlay).convert("RGB")
    alb.paste(blended_face, (0, 0))
    da = ImageDraw.Draw(alb)
    # Eyebrows
    da.polygon([(148, 188), (226, 196), (222, 207), (144, 200)], fill=(40, 28, 20))
    da.polygon([(364, 188), (286, 196), (290, 207), (368, 200)], fill=(40, 28, 20))
    # Eyes (sclera, warm hazel iris, dark pupil, upper lid, specular dot)
    for cx in (192, 320):
        da.ellipse([cx - 30, 212, cx + 30, 246], fill=(238, 234, 226), outline=(52, 36, 28), width=4)
        da.ellipse([cx - 15, 214, cx + 15, 244], fill=(96, 62, 36))
        da.ellipse([cx - 7, 222, cx + 7, 236], fill=(20, 16, 14))
        da.ellipse([cx + 3, 219, cx + 10, 226], fill=(248, 248, 245))
        da.arc([cx - 32, 208, cx + 32, 244], start=190, end=350, fill=(30, 20, 16), width=5)
        dr.ellipse([cx - 30, 212, cx + 30, 246], fill=48)
    # Nose bridge & nostrils
    da.rectangle([244, 220, 268, 290], fill=(216, 168, 136))
    da.ellipse([238, 290, 250, 300], fill=(144, 98, 76))
    da.ellipse([262, 290, 274, 300], fill=(144, 98, 76))
    # Lips
    da.polygon([(222, 344), (244, 336), (256, 340), (268, 336), (290, 344), (274, 358), (238, 358)], fill=(154, 94, 82))
    da.line([224, 346, 288, 346], fill=(96, 54, 48), width=3)

    # Ears & Neck [512, 0, 768, 256] + Hair Strands [512, 256, 1024, 512]
    da.rectangle([512, 0, 1024, 256], fill=(184, 136, 106))
    dr.rectangle([512, 0, 1024, 256], fill=178)
    da.rectangle([512, 256, 1024, 512], fill=(38, 28, 22))
    dr.rectangle([512, 256, 1024, 512], fill=145)
    for hx in range(520, 1020, 10):
        c = 48 if (hx // 10) % 3 == 0 else 28
        da.line([hx, 256, hx + int(rng.integers(-6, 7)), 512], fill=(c + 12, c + 4, c), width=3)
        dh.line([hx, 256, hx, 512], fill=152 if c > 35 else 108, width=3)

    # 2. Ochre / Mustard-Amber Explorer Jacket [0, 512, 512, 840]
    da.rectangle([0, 512, 512, 840], fill=(166, 122, 48))
    dr.rectangle([0, 512, 512, 840], fill=208)
    arr = np.array(alb, dtype=np.int16)
    canvas = (((np.arange(328)[:, None] // 3 + np.arange(512)[None, :] // 3) % 2) * 10 - 5).astype(np.int16)
    arr[512:840, 0:512, :] = np.clip(arr[512:840, 0:512, :] + canvas[:, :, None] + rng.integers(-6, 7, (328, 512, 1)), 0, 255)
    alb = Image.fromarray(arr.astype(np.uint8))
    da = ImageDraw.Draw(alb)
    # Pocket flaps, lapel seams & weathering grime
    for px in (46, 290):
        da.rectangle([px, 560, px + 148, 700], fill=(154, 112, 42), outline=(92, 66, 24), width=4)
        da.rectangle([px - 4, 556, px + 152, 598], fill=(176, 132, 54), outline=(92, 66, 24), width=4)
        dh.rectangle([px - 4, 556, px + 152, 700], fill=150)
    # Dirt/rain splatter on jacket hem
    da.rectangle([0, 770, 512, 840], fill=(118, 86, 36))

    # 3. Dark Cargo Trousers, Inner Vest & Harness Webbing [512, 512, 1024, 840]
    da.rectangle([512, 512, 1024, 840], fill=(38, 44, 40))
    dr.rectangle([512, 512, 1024, 840], fill=214)
    # Heavy harness strap zone [780..1024, 512..840]
    da.rectangle([780, 512, 1024, 840], fill=(32, 34, 32))
    for sy in range(524, 830, 14):
        dh.line([780, sy, 1024, sy], fill=148, width=3)
    # Muted teal expedition shoulder stripe accent on jacket/strap [780..860, 740..840]
    da.rectangle([780, 740, 880, 840], fill=(82, 146, 134))

    # 4. Backpack, Leather Boots, Goggles, Brass & Teal Chest Scanner [0, 840, 1024, 1024]
    # Backpack canvas [0..340, 840..1024]
    da.rectangle([0, 840, 340, 1024], fill=(88, 76, 52))
    dr.rectangle([0, 840, 340, 1024], fill=215)
    # Worn dark brown boots [340..680, 840..1024]
    da.rectangle([340, 840, 680, 1024], fill=(58, 42, 32))
    dr.rectangle([340, 840, 680, 1024], fill=165)
    for ly in range(860, 1000, 18):
        da.line([460, ly, 560, ly], fill=(120, 96, 72), width=3)
    # Metallic goggles rim / buckles [680..860, 840..1024]
    da.rectangle([680, 840, 860, 1024], fill=(108, 104, 92))
    dr.rectangle([680, 840, 860, 1024], fill=82)
    dm.rectangle([680, 840, 860, 1024], fill=215)
    # Goggle glass & Chest Scanner Teal LED [860..1024, 840..1024]
    da.rectangle([860, 840, 950, 1024], fill=(56, 104, 100))
    dr.rectangle([860, 840, 950, 1024], fill=34)
    da.rectangle([950, 840, 1024, 1024], fill=(58, 162, 144))
    de.rectangle([950, 840, 1024, 1024], fill=(42, 142, 126))

    save_pbr_set("lyra", alb, rgh, mtl, hgt, ems, normal_strength=2.1)


if __name__ == "__main__":
    build_pistol_textures()
    build_fp_arms_textures()
    build_lyra_textures()
