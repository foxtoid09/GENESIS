"""Short grass rustle and two close, woody contacts. Deterministic mono PCM."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io.wavfile import write

rng = np.random.default_rng(319)
rate = 24000
t = np.arange(int(rate * .26)) / rate
noise = rng.standard_normal(t.size)
rustle = sosfilt(butter(2, [1250, 6300], fs=rate, btype="bandpass", output="sos"), noise)
y = .15 * rustle * np.exp(-((t - .053) / .042)**2)
for attack, freq, amp in [(.018, 1040, .5), (.081, 745, 1)]:
    s = np.maximum(t-attack, 0)
    ring = np.sin(2*np.pi*freq*s) + .28*np.sin(2*np.pi*freq*1.67*s)
    y += amp*(ring + .29*noise)*(1-np.exp(-900*s))*np.exp(-62*s)
y *= np.clip(t*400, 0, 1)
write(Path(__file__).resolve().parents[1]/"awakening"/"gather.wav", rate,
      (y * 25500 / np.max(np.abs(y))).astype("int16"))
