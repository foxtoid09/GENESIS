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


def gen_combat_sfx() -> None:
    rng = np.random.default_rng(21)
    # Pistol fire
    t = np.linspace(0, 0.24, int(SR * 0.24), endpoint=False)
    crack = bandpass(rng.normal(0, 1, len(t)), 600, 4800) * np.exp(-t * 36)
    punch = np.sin(2 * np.pi * (240 * np.exp(-t * 28) + 65) * t) * np.exp(-t * 24)
    save_wav((crack * 0.65 + punch * 0.55) * 0.85, "pistol_fire.wav")

    # Scattergun fire
    ts = np.linspace(0, 0.45, int(SR * 0.45), endpoint=False)
    boom = lowpass(rng.normal(0, 1, len(ts)), 1400) * np.exp(-ts * 10)
    sub = np.sin(2 * np.pi * (165 * np.exp(-ts * 18) + 42) * ts) * np.exp(-ts * 14)
    rack = bandpass(rng.normal(0, 1, len(ts)), 1200, 3400) * np.exp(-((ts - 0.14) ** 2) / 0.002) * 0.4
    save_wav((boom * 0.8 + sub * 0.7 + rack) * 0.9, "scattergun_fire.wav")

    # Baton swing
    tw = np.linspace(0, 0.18, int(SR * 0.18), endpoint=False)
    whoosh = bandpass(rng.normal(0, 1, len(tw)), 400, 2200) * np.sin(np.pi * tw / 0.18)
    hum = np.sin(2 * np.pi * (320 + 180 * tw / 0.18) * tw) * 0.18
    save_wav((whoosh * 0.55 + hum) * 0.65, "baton_swing.wav")

    # Baton electric hit
    th = np.linspace(0, 0.22, int(SR * 0.22), endpoint=False)
    zap = np.sin(2 * np.pi * 190 * th + 4.0 * np.sin(2 * np.pi * 55 * th)) * np.exp(-th * 16)
    spark = bandpass(rng.normal(0, 1, len(th)), 1800, 6200) * np.exp(-th * 22)
    save_wav((zap * 0.55 + spark * 0.5) * 0.8, "baton_hit.wav")

    # Reload click & empty click
    tr = np.linspace(0, 0.28, int(SR * 0.28), endpoint=False)
    c1 = bandpass(rng.normal(0, 1, len(tr)), 1400, 5200) * np.exp(-((tr - 0.04) ** 2) / 0.00018)
    c2 = bandpass(rng.normal(0, 1, len(tr)), 900, 3800) * np.exp(-((tr - 0.17) ** 2) / 0.00025) * 0.9
    save_wav((c1 + c2) * 0.7, "reload_click.wav")

    te = np.linspace(0, 0.08, int(SR * 0.08), endpoint=False)
    save_wav(bandpass(rng.normal(0, 1, len(te)), 2000, 5800) * np.exp(-te * 85) * 0.55, "empty_click.wav")


def gen_gameplay_sfx() -> None:
    rng = np.random.default_rng(31)
    # Item pickup
    tp = np.linspace(0, 0.14, int(SR * 0.14), endpoint=False)
    save_wav((np.sin(2 * np.pi * 660 * tp) * np.exp(-tp * 22) + np.sin(2 * np.pi * 990 * tp) * np.exp(-tp * 18) * 0.6) * 0.38, "pickup_item.wav")

    # Echo resonance pulse
    te = np.linspace(0, 1.35, int(SR * 1.35), endpoint=False)
    chord = (
        np.sin(2 * np.pi * 220 * te) * 0.40
        + np.sin(2 * np.pi * 330 * te) * 0.30
        + np.sin(2 * np.pi * 440 * te) * 0.22
        + np.sin(2 * np.pi * 659.25 * te) * 0.14
    )
    env = np.sin(np.pi * np.clip(te / 1.35, 0, 1)) ** 0.7 * np.exp(-te * 1.4)
    shimmer = bandpass(rng.normal(0, 1, len(te)), 1100, 3600) * env * 0.18
    save_wav((chord * env + shimmer) * 0.65, "echo_pulse.wav")

    # Quest complete / unlock chime
    tq1 = np.linspace(0, 0.14, int(SR * 0.14), endpoint=False)
    tq2 = np.linspace(0, 0.16, int(SR * 0.16), endpoint=False)
    tq3 = np.linspace(0, 0.36, int(SR * 0.36), endpoint=False)
    n1 = np.sin(2 * np.pi * 440 * tq1) * np.exp(-tq1 * 12)
    n2 = np.sin(2 * np.pi * 554.37 * tq2) * np.exp(-tq2 * 10)
    n3 = np.sin(2 * np.pi * 659.25 * tq3) * np.exp(-tq3 * 6)
    save_wav(np.concatenate([n1, n2, n3]) * 0.42, "quest_complete.wav")

    # Enemy hit & alert & player hurt
    th = np.linspace(0, 0.12, int(SR * 0.12), endpoint=False)
    save_wav((np.sin(2 * np.pi * 150 * np.exp(-th * 20) * th) * 0.6 + lowpass(rng.normal(0, 1, len(th)), 1200) * 0.4) * np.exp(-th * 26) * 0.7, "enemy_hit.wav")

    ta = np.linspace(0, 0.32, int(SR * 0.32), endpoint=False)
    save_wav((np.sin(2 * np.pi * (420 + 260 * np.sin(ta * 14)) * ta) * np.exp(-ta * 7)) * 0.45, "enemy_alert.wav")

    tp2 = np.linspace(0, 0.25, int(SR * 0.25), endpoint=False)
    save_wav((np.sin(2 * np.pi * 92 * tp2) * np.exp(-tp2 * 14) + lowpass(rng.normal(0, 1, len(tp2)), 650) * np.exp(-tp2 * 18) * 0.6) * 0.7, "player_hurt.wav")


def gen_menu_and_ui_audio() -> None:
    rng = np.random.default_rng(42)
    # Tactile industrial hover click (very subtle, muted damped relay)
    th = np.linspace(0, 0.032, int(SR * 0.032), endpoint=False)
    hover = (bandpass(rng.normal(0, 1, len(th)), 900, 2600) * 0.35 + np.sin(2 * np.pi * 195 * th) * 0.22) * np.exp(-th * 130)
    save_wav(hover * 0.45, "ui_hover.wav")

    # Tactile industrial select latch
    ts = np.linspace(0, 0.09, int(SR * 0.09), endpoint=False)
    latch = bandpass(rng.normal(0, 1, len(ts)), 700, 3200) * np.exp(-ts * 75) * 0.45
    tone = (np.sin(2 * np.pi * 240 * ts) * 0.30 + np.sin(2 * np.pi * 360 * ts) * 0.14) * np.exp(-ts * 38)
    save_wav((latch + tone) * 0.55, "ui_select.wav")

    # Muted cancel/back release
    tb = np.linspace(0, 0.07, int(SR * 0.07), endpoint=False)
    back = (bandpass(rng.normal(0, 1, len(tb)), 500, 1900) * 0.38 + np.sin(2 * np.pi * 150 * tb) * 0.25) * np.exp(-tb * 58)
    save_wav(back * 0.48, "ui_back.wav")

    # Menu ambient bed (12s seamless loop: distant forest wind + faint low ancient Halo drone)
    dur = 12.0
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    gust = 0.50 + 0.35 * np.sin(2 * np.pi * (1.0 / 12.0) * t) + 0.15 * np.cos(2 * np.pi * (3.0 / 12.0) * t)
    wind = bandpass(rng.normal(0, 1, len(t)), 140, 720) * gust * 0.38
    sub_halo = (
        0.24 * np.sin(2 * np.pi * 44.0 * t)
        + 0.14 * np.sin(2 * np.pi * 66.0 * t)
        + 0.06 * np.sin(2 * np.pi * 132.0 * t)
    ) * (0.65 + 0.35 * np.sin(2 * np.pi * (2.0 / 12.0) * t))
    save_wav((wind + sub_halo) * 0.34, "menu_ambience.wav", loop_fade=True)


if __name__ == "__main__":
    gen_step_metal()
    gen_step_earth()
    gen_door_airlock()
    gen_terminal_beep()
    gen_flashlight_click()
    gen_ambience_chamber()
    gen_ambience_wind()
    gen_combat_sfx()
    gen_gameplay_sfx()
    gen_menu_and_ui_audio()
