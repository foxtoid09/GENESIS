"""Offline Foley for Haven. Run with Python, NumPy and SciPy."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io.wavfile import write

rng = np.random.default_rng(5260)
rate = 24000
out = Path(__file__).resolve().parents[1] / "awakening"

def band(t, lo, hi):
    a = sosfilt(butter(3, [lo, hi], fs=rate, btype="bandpass", output="sos"), rng.normal(size=len(t)))
    return a / a.std()

def render(name, length, count, low, high, decay):
    t = np.arange(int(rate*length))/rate
    y = band(t, low, high)*0.17
    for at in rng.uniform(0, length, count):
        section = slice(int(at*rate), int((at+decay*6)*rate))
        u = t[section]-at
        f = rng.uniform(low, high)
        tone = np.sin(6.283*u*f*(1+u*.42)) if name=="pour" else band(u, low, high)
        y[section] += rng.uniform(.18,1)*tone*np.exp(-u/decay)
    if name=="chill":
        y += band(t, 250, 1750)*(.5+.25*np.sin(38*t))*np.exp(-((t-1.6)**2)*2)
    if name=="gasp":
        y += band(t, 400, 2400)*np.exp(-((t-.23)**2)*26)
    y *= np.minimum(t*24, 1)*np.minimum((length-t)*3, 1)
    write(out/(name+".wav"),rate,(y*27000/abs(y).max()).astype("int16"))

render("pour",2.8,240,270,1600,.022)
render("fracture",4.4,46,46,455,.067)
render("scree",4.0,180,600,6700,.016)
render("chill",4.3,6,65,475,.27)
render("gasp",1.12,3,240,1180,.045)
