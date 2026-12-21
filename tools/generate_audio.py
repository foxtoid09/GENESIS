"""Generate original procedural audio (.wav) for GENESIS."""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, lfilter

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "audio"
OUT_DIR.mkdir(parents=True, exist_ok=True)
SR = 44100


def save_wav(samples: np.ndarray, name: str, loop_fade: bool = False) -> None:
    s = np.clip(samples, -1.0, 1.0)
    if loop_fade:
        fade_len = min(int(0.15 * SR), len(s) // 4)
        w = np.linspace(0.0, 1.0, fade_len)
        s[:fade_len] *= w
        s[-fade_len:] *= w[::-1]
    pcm = (s * 32767.0).astype(np.int16)
    with wave.open(str(OUT_DIR / name), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"Generated {name} ({len(s)/SR:.2f}s)")


def lowpass(data: np.ndarray, cutoff: float) -> np.ndarray:
    b, a = butter(3, cutoff / (0.5 * SR), btype="low")
    return lfilter(b, a, data)


def bandpass(data: np.ndarray, low: float, high: float) -> np.ndarray:
    b, a = butter(2, [low / (0.5 * SR), high / (0.5 * SR)], btype="band")
    return lfilter(b, a, data)


def gen_step_metal() -> None:
    rng = np.random.default_rng(11)
    t = np.linspace(0, 0.18, int(SR * 0.18), endpoint=False)
    thud = np.sin(2 * np.pi * (140 * np.exp(-t * 18) + 55) * t) * np.exp(-t * 24)
    ping = np.sin(2 * np.pi * 620 * t) * np.exp(-t * 40) * 0.22
    grit = bandpass(rng.normal(0, 1, len(t)), 500, 2600) * np.exp(-t * 32) * 0.25
    save_wav((thud * 0.65 + ping + grit) * 0.7, "step_metal.wav")


def gen_step_earth() -> None:
    rng = np.random.default_rng(12)
    t = np.linspace(0, 0.2, int(SR * 0.2), endpoint=False)
    thud = np.sin(2 * np.pi * 95 * np.exp(-t * 14) * t) * np.exp(-t * 20) * 0.45
    crunch = bandpass(rng.normal(0, 1, len(t)), 400, 2200) * np.exp(-t * 22) * 0.4
    save_wav((thud + crunch) * 0.65, "step_earth.wav")


def gen_door_airlock() -> None:
    rng = np.random.default_rng(13)
    dur = 1.4
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Latch clunk at start
    latch = np.sin(2 * np.pi * 110 * t) * np.exp(-t * 28) * 0.5
    # Pneumatic hiss
    hiss_env = np.exp(-((t - 0.18) ** 2) / 0.03) * 0.45
    hiss = bandpass(rng.normal(0, 1, len(t)), 1500, 5500) * hiss_env
    # Servo slide rumble
    servo_env = np.sin(np.pi * np.clip(t / dur, 0, 1))
    servo = (np.sin(2 * np.pi * 58 * t) + 0.5 * np.sin(2 * np.pi * 116 * t)) * servo_env * 0.28
    save_wav(latch + hiss + servo, "door_airlock.wav")


def gen_terminal_beep() -> None:
    t1 = np.linspace(0, 0.09, int(SR * 0.09), endpoint=False)
    t2 = np.linspace(0, 0.16, int(SR * 0.16), endpoint=False)
    p1 = np.sin(2 * np.pi * 587.33 * t1) * np.exp(-t1 * 18)
    p2 = np.sin(2 * np.pi * 880.0 * t2) * np.exp(-t2 * 14)
    sig = np.concatenate([p1, p2]) * 0.45
    save_wav(sig, "terminal_beep.wav")


def gen_flashlight_click() -> None:
    rng = np.random.default_rng(14)
    t = np.linspace(0, 0.06, int(SR * 0.06), endpoint=False)
    click = bandpass(rng.normal(0, 1, len(t)), 1800, 6500) * np.exp(-t * 95) * 0.6
    pop = np.sin(2 * np.pi * 320 * t) * np.exp(-t * 80) * 0.35
    save_wav(click + pop, "flashlight_click.wav")


def gen_ambience_chamber() -> None:
    rng = np.random.default_rng(15)
    dur = 6.0
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    # Seamless phase-aligned frequencies (multiples of 1/6 Hz)
    drone = (
        0.35 * np.sin(2 * np.pi * 48.0 * t)
        + 0.20 * np.sin(2 * np.pi * 72.0 * t)
        + 0.08 * np.sin(2 * np.pi * 120.0 * t)
    )
    lfo = 0.75 + 0.25 * np.sin(2 * np.pi * (1.0 / 3.0) * t)
    air = lowpass(rng.normal(0, 1, len(t)), 420) * 0.25
    save_wav((drone * lfo + air) * 0.28, "ambience_chamber.wav", loop_fade=True)


def gen_ambience_wind() -> None:
    rng = np.random.default_rng(16)
    dur = 8.0
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * 0.25 * t) * np.cos(2 * np.pi * 0.125 * t)
    wind = bandpass(rng.normal(0, 1, len(t)), 180, 950) * gust
    shimmer = np.sin(2 * np.pi * 220.0 * t) * 0.015 * gust
    save_wav((wind * 0.45 + shimmer) * 0.35, "ambience_wind.wav", loop_fade=True)


if __name__ == "__main__":
    gen_step_metal()
    gen_step_earth()
    gen_door_airlock()
    gen_terminal_beep()
    gen_flashlight_click()
    gen_ambience_chamber()
    gen_ambience_wind()
