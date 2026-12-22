"""Generate original mono wildlife, water, stone and breath tracks."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io.wavfile import write
out = Path(__file__).resolve().parents[1] / "awakening"
rng = np.random.default_rng(845)
rate = 24000
def time(seconds):
    return np.arange(int(rate * seconds)) / rate

def noise(t, lo, hi):
    y = sosfilt(butter(3,[lo,hi],fs=rate,btype='bandpass',output='sos'),rng.normal(size=len(t)))
    return y / y.std()

def save(name, y):
    n = min(400,len(y)//2)
    y[:n] *= np.linspace(0,1,n)
    y[-n:] *= np.linspace(1,0,n)
    write(out / (name+'.wav'),rate,(y/max(abs(y))*29000).astype('int16'))

t = time(28)
save('river',noise(t,90,730)*.55+noise(t,630,6000)*(.38+.08*np.sin(2*t)))
save('leaves',noise(t,58,280)*(.7+.23*np.sin(t*.9))+noise(t,2100,8400)*(.24+.14*np.sin(t*1.57)))
song = t*0
for i in [1,3,6,6.8,11,14,17,21,23,26]:
    f = rng.uniform(1550,3550)
    for j in range(rng.integers(2,6)):
        x = time(rng.uniform(.09,.28))
        p = int(rate*(i+j*.28))
        a = np.cumsum(f*(1+.21*np.sin(x*24+j)+.04*np.sin(x*130)))*np.pi*2/rate
        song[p:p+len(x)] += (np.sin(a)+.18*np.sin(a*2))*np.hanning(len(x))*rng.uniform(.2,.82)
save('calls',song)
for name,count,duration in [('snap',6,.32),('shatter',92,1.85)]:
    track = time(duration+1)*0
    for i in range(count):
        x = time(.65)
        p = int(rate*duration*rng.random()**2)
        f = rng.uniform(125,3100)
        track[p:p+len(x)] += (.42*np.sin(x*f*6.28)+noise(x,210,9000))*np.exp(-x*rng.uniform(21,118))*(1-p/len(track))
    save(name,track+noise(track,50,190)*np.exp(-time(duration+1)*4))
t = time(4.1)
save('breath',(noise(t,290,1600)+.4*noise(t,140,510))*(np.exp(-((t-1.12)/.57)**2)+.76*np.exp(-((t-2.98)/.69)**2))+.46*noise(t,90,190)*np.exp(-((t-2.76)/.54)**2))

# First Steps. Short impacts share a heel-to-toe envelope.
t = time(.49)
strike = np.exp(-t*20)+.42*np.exp(-np.abs(t-.125)*27)
save("step_stone",strike*(noise(t,140,880)+.45*noise(t,2500,5100))+.5*np.sin(t*760)*np.exp(-28*t))
save("step_grass",strike*noise(t,72,340)+noise(t,1500,8200)*(.58*np.exp(-abs(t-.12)*13)))
splash = noise(t,650,6800)*np.exp(-abs(t-.08)*11)
for delay in rng.uniform(.03,.28,20):
    x=np.maximum(t-delay,0)
    splash += .38*np.sin(x*(rng.uniform(2400,9700)+18000*x))*np.exp(-37*x)
save("step_water",splash+strike*noise(t,86,390))
t=time(6.5)
swell = noise(t,94,447)*.093
for f,amp in [(146.83,.5),(220,.32),(293.66,.26),(349.23,.14),(440,.07)]:
    swell += amp*np.sin(2*np.pi*f*t+.25*np.sin(2*t))*np.exp(-t*f*.00036)
save("remembrance",swell*np.sin(t*np.pi/6.5)**1.7)
