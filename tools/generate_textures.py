"""Generate original pixelated retro textures for GENESIS."""
from pathlib import Path
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def save_pixel_png(arr: np.ndarray, name: str) -> None:
    arr_u8 = np.clip(arr, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr_u8, mode="RGB")
    img.save(OUT_DIR / name)
    print(f"Generated {name} ({img.size[0]}x{img.size[1]})")


def make_value_noise(h: int, w: int, seed: int, scale: int = 8) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh, gw = max(2, h // scale), max(2, w // scale)
    grid = rng.random((gh, gw))
    # Tileable nearest/bilinear mix via np.kron + box blur
    up = np.kron(grid, np.ones((max(1, h // gh), max(1, w // gw))))[:h, :w]
    fine = rng.random((h, w))
    return 0.65 * up + 0.35 * fine


def gen_concrete_wall() -> None:
    h, w = 128, 128
    n = make_value_noise(h, w, seed=101, scale=16)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 68 + n * 28
    base[..., 1] = 75 + n * 30
    base[..., 2] = 82 + n * 30
    # Panel seams
    base[0:2, :, :] *= 0.55
    base[64:66, :, :] *= 0.6
    base[:, 0:2, :] *= 0.55
    base[:, 64:66, :] *= 0.6
    # Bottom damp moss/grime gradient
    y_grad = np.linspace(0.0, 1.0, h)[:, None]
    grime = (y_grad ** 2.2) * (0.4 + 0.6 * n)
    base[..., 0] -= grime * 20
    base[..., 1] += grime * 8
    base[..., 2] -= grime * 22
    # Quantize slightly for crisp PS1/PS2 feel
    base = np.round(base / 8.0) * 8.0
    save_pixel_png(base, "concrete_wall.png")


def gen_metal_floor() -> None:
    h, w = 64, 64
    n = make_value_noise(h, w, seed=202, scale=8)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 44 + n * 18
    base[..., 1] = 52 + n * 20
    base[..., 2] = 60 + n * 22
    # Tile border + ribs
    base[0:2, :, :] *= 0.45
    base[:, 0:2, :] *= 0.45
    for i in range(4, 64, 8):
        base[i:i+2, 4:60, :] += 14
    # Subtle rivets in corners
    for ry in (4, 58):
        for rx in (4, 58):
            base[ry:ry+2, rx:rx+2, :] += 26
    base = np.round(base / 6.0) * 6.0
    save_pixel_png(base, "metal_floor.png")


def gen_rusted_hull() -> None:
    h, w = 64, 64
    n1 = make_value_noise(h, w, seed=303, scale=8)
    n2 = make_value_noise(h, w, seed=304, scale=4)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 54 + n1 * 24
    base[..., 1] = 66 + n1 * 22
    base[..., 2] = 70 + n1 * 20
    rust_mask = np.clip((n2 - 0.52) * 3.0, 0.0, 1.0)
    base[..., 0] = base[..., 0] * (1 - rust_mask) + 122 * rust_mask
    base[..., 1] = base[..., 1] * (1 - rust_mask) + 64 * rust_mask
    base[..., 2] = base[..., 2] * (1 - rust_mask) + 42 * rust_mask
    base[0, :, :] *= 0.6
    base[:, 0, :] *= 0.6
    base = np.round(base / 8.0) * 8.0
    save_pixel_png(base, "rusted_hull.png")


def gen_moss_ground() -> None:
    h, w = 128, 128
    n1 = make_value_noise(h, w, seed=401, scale=16)
    n2 = make_value_noise(h, w, seed=402, scale=4)
    moss = np.clip((n1 * 0.6 + n2 * 0.4 - 0.32) * 2.2, 0.0, 1.0)
    base = np.zeros((h, w, 3), dtype=np.float32)
    # Dirt + moss blend
    base[..., 0] = 72 * (1 - moss) + 52 * moss + (n2 - 0.5) * 18
    base[..., 1] = 58 * (1 - moss) + 92 * moss + (n2 - 0.5) * 24
    base[..., 2] = 44 * (1 - moss) + 48 * moss + (n2 - 0.5) * 14
    base = np.round(base / 6.0) * 6.0
    save_pixel_png(base, "moss_ground.png")


def gen_bark_pine() -> None:
    h, w = 64, 64
    rng = np.random.default_rng(505)
    col_noise = rng.random((1, w))
    fine = rng.random((h, w))
    ridge = np.sin(np.linspace(0, 10 * np.pi, w))[None, :] * 0.5 + 0.5
    v = 0.5 * col_noise + 0.3 * ridge + 0.2 * fine
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 44 + v * 36
    base[..., 1] = 36 + v * 28
    base[..., 2] = 28 + v * 20
    # Subtle green lichen specks
    lichen = (fine > 0.88) & (ridge < 0.45)
    base[lichen] = [56, 84, 52]
    save_pixel_png(base, "bark_pine.png")


def gen_foliage_pine() -> None:
    h, w = 64, 64
    rng = np.random.default_rng(606)
    n = make_value_noise(h, w, seed=607, scale=4)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 26 + n * 28
    base[..., 1] = 54 + n * 48
    base[..., 2] = 34 + n * 26
    tips = rng.random((h, w)) > 0.82
    base[tips] += [14, 24, 10]
    base = np.round(base / 6.0) * 6.0
    save_pixel_png(base, "foliage_pine.png")


def gen_monolith_stone() -> None:
    h, w = 64, 64
    n = make_value_noise(h, w, seed=707, scale=8)
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[..., 0] = 34 + n * 22
    base[..., 1] = 40 + n * 24
    base[..., 2] = 46 + n * 26
    # Geometric etched lines
    base[16, 8:56, :] += 18
    base[48, 8:56, :] += 18
    base[16:48, 8, :] += 14
    base[16:48, 55, :] += 14
    base = np.round(base / 6.0) * 6.0
    save_pixel_png(base, "monolith_stone.png")


def gen_emissives() -> None:
    h, w = 32, 32
    yy, xx = np.mgrid[0:h, 0:w]
    pulse = 0.8 + 0.2 * np.sin(xx * 0.4) * np.cos(yy * 0.4)
    cyan = np.zeros((h, w, 3), dtype=np.float32)
    cyan[..., 0] = 45 * pulse
    cyan[..., 1] = 225 * pulse
    cyan[..., 2] = 200 * pulse
    save_pixel_png(cyan, "emissive_cyan.png")

    amber = np.zeros((h, w, 3), dtype=np.float32)
    amber[..., 0] = 245 * pulse
    amber[..., 1] = 148 * pulse
    amber[..., 2] = 42 * pulse
    save_pixel_png(amber, "emissive_amber.png")


if __name__ == "__main__":
    gen_concrete_wall()
    gen_metal_floor()
    gen_rusted_hull()
    gen_moss_ground()
    gen_bark_pine()
    gen_foliage_pine()
    gen_monolith_stone()
    gen_emissives()
