"""Generate detailed original retro textures (RGB & RGBA) for GENESIS."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def save_png(arr: np.ndarray, name: str, mode: str = "RGB") -> None:
    arr_u8 = np.clip(arr, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr_u8, mode=mode)
    img.save(OUT_DIR / name)
    print(f"Generated {name} ({img.size[0]}x{img.size[1]} {mode})")


def fbm_tile(h: int, w: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    weights = [(16, 0.45), (8, 0.30), (4, 0.15), (2, 0.10)]
    for scale, wt in weights:
        gh, gw = max(2, h // scale), max(2, w // scale)
        g = rng.random((gh, gw), dtype=np.float32)
        up = np.kron(g, np.ones((max(1, h // gh), max(1, w // gw)), dtype=np.float32))[:h, :w]
        acc += up * wt
    return acc


def gen_concrete_wall() -> None:
    h, w = 128, 128
    n = fbm_tile(h, w, 101)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 66 + n * 34
    base[..., 1] = 71 + n * 34
    base[..., 2] = 75 + n * 34

    # Panel seams + bevel highlight
    for pos in (0, 64):
        base[pos:pos + 2, :, :] *= 0.48
        base[pos + 2:pos + 3, :, :] += 10
        base[:, pos:pos + 2, :] *= 0.48
        base[:, pos + 2:pos + 3, :] += 10

    # Formwork tie-rod holes
    for hy in (16, 48, 80, 112):
        for hx in (16, 48, 80, 112):
            base[hy:hy + 2, hx:hx + 2, :] *= 0.4

    # Water drip stains & damp mossy bottom
    col_streak = fbm_tile(h, w, 102)
    y_grad = np.linspace(0.0, 1.0, h)[:, None]
    grime = (y_grad ** 1.8) * (0.35 + 0.65 * col_streak)
    base[..., 0] -= grime * 22
    base[..., 1] += grime * 6
    base[..., 2] -= grime * 24

    # Hairline diagonal crack
    for i in range(28, 86):
        cx = int(42 + np.sin(i * 0.18) * 4 + (i - 28) * 0.35)
        if 0 <= cx < w - 1:
            base[i, cx:cx + 2, :] *= 0.45

    base = np.round(base / 5.0) * 5.0
    save_png(base, "concrete_wall.png")


def gen_concrete_damaged() -> None:
    h, w = 128, 128
    n = fbm_tile(h, w, 111)
    n2 = fbm_tile(h, w, 112)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 62 + n * 30
    base[..., 1] = 65 + n * 30
    base[..., 2] = 68 + n * 30

    # Exposed dark spall patch & rusted rebar streaks
    spall = n2 > 0.62
    base[spall, 0] = 36 + n[spall] * 18
    base[spall, 1] = 34 + n[spall] * 16
    base[spall, 2] = 34 + n[spall] * 16
    for rx in (44, 62, 80):
        mask = spall & (np.abs(np.arange(w)[None, :] - rx) <= 1)
        base[mask] = [108, 56, 36]

    base = np.round(base / 5.0) * 5.0
    save_png(base, "concrete_damaged.png")


def gen_metal_floor() -> None:
    h, w = 128, 128
    n = fbm_tile(h, w, 202)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 38 + n * 22
    base[..., 1] = 44 + n * 24
    base[..., 2] = 50 + n * 26

    # 2x2 floor grating panels
    for p in (0, 64):
        base[p:p + 2, :, :] *= 0.4
        base[:, p:p + 2, :] *= 0.4
        base[p + 2:p + 3, :, :] += 12
    # Perforated slots & diamond ribs
    for y in range(6, 124, 8):
        for x in range(6, 124, 8):
            if (x % 64 > 4) and (y % 64 > 4):
                base[y:y + 3, x:x + 2, :] *= 0.62
                base[y + 3:y + 4, x:x + 2, :] += 10
    # Subtle oil & rust wear
    oil = np.clip((n - 0.65) * 3.0, 0.0, 1.0)
    base[..., 0] = base[..., 0] * (1 - oil * 0.5) + 75 * oil * 0.5
    base[..., 1] = base[..., 1] * (1 - oil * 0.5) + 46 * oil * 0.5
    base[..., 2] = base[..., 2] * (1 - oil * 0.5) + 32 * oil * 0.5
    base = np.round(base / 4.0) * 4.0
    save_png(base, "metal_floor.png")


def gen_hazard_stripe() -> None:
    h, w = 64, 64
    n = fbm_tile(h, w, 250)
    yy, xx = np.mgrid[0:h, 0:w]
    stripe = ((xx + yy) // 10) % 2 == 0
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[stripe] = [188, 128, 32]
    base[~stripe] = [34, 36, 38]
    # Chipped wear
    chip = n > 0.72
    base[chip] = base[chip] * 0.55 + 24
    save_png(base, "hazard_stripe.png")


def gen_warning_sign() -> None:
    img = Image.new("RGB", (64, 64), (42, 46, 48))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, 61, 61], outline=(185, 130, 38), width=2)
    d.rectangle([4, 4, 59, 16], fill=(185, 130, 38))
    # Hazard triangle
    d.polygon([(32, 22), (18, 46), (46, 46)], fill=(205, 145, 40), outline=(25, 25, 25))
    d.rectangle([30, 29, 33, 39], fill=(25, 25, 25))
    d.rectangle([30, 41, 33, 43], fill=(25, 25, 25))
    # Stencil lines
    d.rectangle([12, 51, 52, 53], fill=(175, 185, 180))
    d.rectangle([18, 56, 46, 58], fill=(135, 145, 140))
    arr = np.array(img, dtype=np.float32)
    n = fbm_tile(64, 64, 260)
    arr *= (0.78 + 0.28 * n[..., None])
    save_png(arr, "warning_sign.png")


def gen_rusted_hull() -> None:
    h, w = 128, 128
    n1 = fbm_tile(h, w, 303)
    n2 = fbm_tile(h, w, 304)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 52 + n1 * 26
    base[..., 1] = 61 + n1 * 24
    base[..., 2] = 66 + n1 * 22
    rust = np.clip((n2 - 0.55) * 3.2, 0.0, 1.0)
    base[..., 0] = base[..., 0] * (1 - rust) + 118 * rust
    base[..., 1] = base[..., 1] * (1 - rust) + 60 * rust
    base[..., 2] = base[..., 2] * (1 - rust) + 38 * rust
    base[0:2, :, :] *= 0.55
    base[:, 0:2, :] *= 0.55
    base = np.round(base / 5.0) * 5.0
    save_png(base, "rusted_hull.png")


def gen_moss_ground() -> None:
    h, w = 128, 128
    n1 = fbm_tile(h, w, 401)
    n2 = fbm_tile(h, w, 402)
    moss = np.clip((n1 * 0.65 + n2 * 0.35 - 0.30) * 2.4, 0.0, 1.0)
    base = np.zeros((h, w, 3), dtype=np.float32)
    # Deep humus earth & lush forest moss
    base[..., 0] = 66 * (1 - moss) + 46 * moss + (n2 - 0.5) * 22
    base[..., 1] = 54 * (1 - moss) + 86 * moss + (n2 - 0.5) * 26
    base[..., 2] = 38 * (1 - moss) + 40 * moss + (n2 - 0.5) * 14
    pebbles = n2 > 0.88
    base[pebbles] += [24, 24, 22]
    base = np.round(base / 5.0) * 5.0
    save_png(base, "moss_ground.png")


def gen_stone_path() -> None:
    h, w = 128, 128
    n = fbm_tile(h, w, 450)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 84 + n * 28
    base[..., 1] = 88 + n * 26
    base[..., 2] = 80 + n * 24
    # Flagstone joints with moss
    for y in (0, 42, 86):
        base[y:y + 3, :, :] = [48, 72, 42]
    for x in (0, 64):
        base[0:42, x:x + 3, :] = [48, 72, 42]
        base[86:128, x:x + 3, :] = [48, 72, 42]
    for x in (32, 96):
        base[42:86, x:x + 3, :] = [48, 72, 42]
    base = np.round(base / 5.0) * 5.0
    save_png(base, "stone_path.png")


def gen_cliff_rock() -> None:
    h, w = 128, 128
    n1 = fbm_tile(h, w, 480)
    n2 = fbm_tile(h, w, 481)
    strata = np.sin(np.linspace(0, 14 * np.pi, h))[:, None] * 0.5 + 0.5
    v = 0.45 * n1 + 0.35 * strata + 0.20 * n2
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 52 + v * 42
    base[..., 1] = 56 + v * 42
    base[..., 2] = 58 + v * 40
    lichen = (n2 > 0.78) & (n1 > 0.55)
    base[lichen] = [68, 92, 62]
    base = np.round(base / 5.0) * 5.0
    save_png(base, "cliff_rock.png")


def gen_bark_pine() -> None:
    h, w = 64, 64
    rng = np.random.default_rng(505)
    col_noise = rng.random((1, w))
    fine = rng.random((h, w))
    ridge = np.sin(np.linspace(0, 12 * np.pi, w))[None, :] * 0.5 + 0.5
    v = 0.45 * col_noise + 0.35 * ridge + 0.20 * fine
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 42 + v * 40
    base[..., 1] = 32 + v * 30
    base[..., 2] = 24 + v * 20
    lichen = (fine > 0.86) & (ridge < 0.42)
    base[lichen] = [52, 82, 46]
    save_png(base, "bark_pine.png")


def gen_foliage_pine() -> None:
    h, w = 128, 128
    n = fbm_tile(h, w, 607)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 24 + n * 34
    base[..., 1] = 48 + n * 58
    base[..., 2] = 28 + n * 28
    tips = n > 0.74
    base[tips] += [14, 24, 8]
    base = np.round(base / 5.0) * 5.0
    save_png(base, "foliage_pine.png")


def gen_grass_tuft() -> None:
    h, w = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(777)
    # Draw crisp overlapping grass & fern blades from bottom edge
    for _ in range(28):
        bx = int(rng.integers(8, w - 8))
        tip_x = int(np.clip(bx + rng.integers(-14, 15), 2, w - 3))
        tip_y = int(rng.integers(8, 38))
        width = int(rng.integers(2, 4))
        col = (
            int(rng.integers(42, 76)),
            int(rng.integers(78, 132)),
            int(rng.integers(36, 62)),
            255,
        )
        d.polygon([(bx - width, h - 1), (bx + width, h - 1), (tip_x, tip_y)], fill=col)
    arr = np.array(img, dtype=np.float32)
    # Darken root base for grounded contact feel
    y_grad = np.linspace(0.55, 1.0, h)[:, None, None]
    arr[..., :3] *= y_grad[::-1]
    save_png(arr, "grass_tuft.png", mode="RGBA")


def gen_monolith_stone() -> None:
    h, w = 128, 128
    n = fbm_tile(h, w, 707)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 32 + n * 26
    base[..., 1] = 37 + n * 28
    base[..., 2] = 43 + n * 30
    for y in (24, 64, 104):
        base[y:y + 2, 12:116, :] += 16
    base = np.round(base / 5.0) * 5.0
    save_png(base, "monolith_stone.png")


def gen_emissives() -> None:
    h, w = 32, 32
    yy, xx = np.mgrid[0:h, 0:w]
    scan = 0.82 + 0.18 * np.sin(yy * 0.8)
    cyan = np.zeros((h, w, 3), dtype=np.float32)
    cyan[..., 0] = 42 * scan
    cyan[..., 1] = 210 * scan
    cyan[..., 2] = 190 * scan
    save_png(cyan, "emissive_cyan.png")

    amber = np.zeros((h, w, 3), dtype=np.float32)
    amber[..., 0] = 235 * scan
    amber[..., 1] = 140 * scan
    amber[..., 2] = 38 * scan
    save_png(amber, "emissive_amber.png")


if __name__ == "__main__":
    gen_concrete_wall()
    gen_concrete_damaged()
    gen_metal_floor()
    gen_hazard_stripe()
    gen_warning_sign()
    gen_rusted_hull()
    gen_moss_ground()
    gen_stone_path()
    gen_cliff_rock()
    gen_bark_pine()
    gen_foliage_pine()
    gen_grass_tuft()
    gen_monolith_stone()
    gen_emissives()
