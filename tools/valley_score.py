"""Render the original valley motifs and dry menu foley. No samples or downloads."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt
import soundfile as sf

out = Path(__file__).resolve().parents[1] / "awakening" / "score"
out.mkdir(exist_ok=True)
rng = np.random.default_rng(736)
rate = 24000
tau = 2 * np.pi


def save(name, data):
    data = data / np.max(abs(data)) * .76
    sf.write(out / (name + ".ogg"), data, rate, subtype="VORBIS")


def score(name, notes):
    t = np.arange(12 * rate) / rate
    a = np.zeros((len(t), 2))
    for i, note in enumerate(notes):
        f = 440 * 2 ** ((note - 69) / 12)
        start = [0, .18, .55, 1.4, 3.5, 4.14, 6.0][i]
        u = np.clip(t - start, 0, None)
        for side in range(2):
            phase = tau * f * u
            pad = (np.sin(phase + side * .2) + .64 * np.sin(phase * (1.003 - side * .006))
                   + .23 * np.sin(phase * 2.001))
            pad *= (1 - np.exp(-1.3 * u)) * np.exp(-u * .39)
            key = sum(np.sin(phase * h * (1 + .00009*h*h)) * np.exp(-u * (.71 + h * .27)) / h**1.5
                      for h in range(1, 7)) * (1 - np.exp(-62*u))
            a[:, side] += (.53 * pad + key * (.3 if i < 2 else .91)) * (.8 + .2 * ((i+side) % 2))
    for delay in [.082, .143, .25, .377]:
        n = int(rate * delay)
        a[n:] += .18 * a[:-n, ::-1]
    save(name, a * np.clip((12-t[:, None]) / 3, 0, 1)**2)


score("sun", [50, 57, 62, 69, 76, 73, 69])
score("stone", [47, 54, 62, 66, 69, 64, 62])
score("evening", [43, 50, 59, 62, 69, 66, 59])
score("return", [45, 52, 59, 64, 66, 69, 76])
score("home", [50, 57, 66, 69, 73, 76, 74])
for name, f, rustle, length in [
        ("hover", 880, .03, .09), ("press", 510, .10, .16),
        ("open", 380, .34, .35), ("close", 290, .28, .28),
        ("grip", 205, .27, .32), ("made", 630, .18, .46)]:
    t = np.arange(round(length * rate)) / rate
    noise = sosfilt(butter(2, [490, 5300], fs=rate, btype="bandpass", output="sos"),
                    rng.standard_normal(t.size))
    y = noise * rustle * np.sin(np.pi*t/length)**2 * (.8 + .2*np.sin(91*t))
    for j in range(2 if length > .2 else 1):
        u = np.maximum(t - length * (.15 + .38*j), 0)
        p = tau * f * (1 + j*(.5 if name == "made" else -.22)) * u
        y += (np.sin(p) + .4*np.sin(p*1.71) + .23*noise) * (1-np.exp(-980*u))*np.exp(-u*14/length)
    save(name, y)
