"""Deterministic bowed fifth, sub and wind chimes. Requires NumPy and SoundFile."""
from pathlib import Path
import numpy as np
import soundfile as sf

t = np.arange(24000*10)/24000
p = 2*np.pi*t
bow = sum(np.sin(p*73.416*h+.16*h*np.sin(p*4.4))/h**1.55 for h in range(1,10))
air = sum(np.sin(p*f+.28*np.sin(p*.4)) for f in (880,881,1320,1470,1763))
wave = (.65*bow+.6*np.sin(p*36.708)+.36*np.sin(p*110))*np.exp(-.5*((t-2.8)/1.86)**2)
wave += .035*air*np.exp(-.5*((t-4.0)/1.27)**2)
wave *= np.clip(t/1.8,0,1)**2*np.clip((10-t)/2,0,1)
sf.write(Path(__file__).resolve().parents[1]/"awakening/score/title.ogg",wave*.72/max(abs(wave)),24000)
