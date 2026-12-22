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

# Milestone 3: Cave mineral drip, wood chopping, tree fall, flint spark & campfire loop.
t = time(1.85)
drop = np.sin(2*np.pi*(740+620*np.minimum(t/.065,1))*t)*np.exp(-t*28)
ring = (np.sin(2*np.pi*523.25*t)*.36+np.sin(2*np.pi*783.99*t)*.22+np.sin(2*np.pi*1046.5*t)*.11)*np.exp(-t*2.4)*np.minimum(t/.03,1)
save("drip",drop*.7+ring+noise(t,380,1400)*np.exp(-t*32)*.14)

t = time(.26)
chop_thud = np.sin(2*np.pi*(210*np.exp(-t*24)+78)*t)*np.exp(-t*22)
chop_snap = noise(t,620,4200)*np.exp(-t*34)*.68+np.sin(2*np.pi*1120*t)*np.exp(-t*65)*.28
save("chop",chop_thud*.75+chop_snap)

t = time(1.55)
crack = noise(t,480,3600)*np.exp(-((t-.14)/.065)**2)*.65
creak = np.sin(2*np.pi*(135-40*t)*t)*np.exp(-((t-.26)/.16)**2)*.32
thump = (np.sin(2*np.pi*66*np.maximum(t-.78,0))*np.exp(-np.maximum(t-.78,0)*9)*.85+noise(t,90,620)*np.exp(-((t-.84)/.13)**2)*.78)*(t>=.76)
brush = noise(t,900,5200)*np.exp(-((t-.92)/.22)**2)*.38
save("tree_fall",crack+creak+thump+brush)

t = time(.55)
flint_strike = noise(t,2400,9200)*np.exp(-t*58)*.75+np.sin(2*np.pi*3100*t)*np.exp(-t*82)*.35
whoosh = noise(t,260,1800)*np.exp(-((t-.2)/.11)**2)*.62
save("spark",flint_strike+whoosh)

t = time(5.0)
fire_bed = noise(t,85,460)*.34+noise(t,700,2900)*(.14+.05*np.sin(t*2.5))
pops = t*0
for delay in rng.uniform(.08,4.85,34):
    x = np.maximum(t-delay,0)
    pops += (.45*noise(t,1800,7600)+.35*np.sin(x*rng.uniform(1100,3200)))*np.exp(-x*135)*(t>=delay)*rng.uniform(.35,1.0)
save("fire_loop",fire_bed+pops*.68)

# Milestone 4: Water swimming/submersion/drinking and night-to-dawn shelter rest.
t = time(.48)
stroke = noise(t,180,1400)*np.sin(np.pi*t/.48)**1.2*.65 + noise(t,1400,4800)*np.exp(-((t-.18)/.08)**2)*.35
save("swim_stroke",stroke)

t = time(.55)
sub_low = np.sin(2*np.pi*(160*np.exp(-t*8)+55)*t)*np.exp(-t*6)*.65
bubbles = t*0
for delay in rng.uniform(.04,.38,14):
    x = np.maximum(t-delay,0)
    bubbles += np.sin(2*np.pi*(rng.uniform(420,980)+680*x)*x)*np.exp(-x*28)*(t>=delay)*.22
save("submerge",sub_low+bubbles+noise(t,220,1100)*np.exp(-t*9)*.35)

t = time(.52)
resurf = noise(t,600,5200)*np.exp(-t*10)*.58 + noise(t,120,700)*np.exp(-((t-.14)/.09)**2)*.42
save("resurface",resurf)

t = time(.42)
gulps = np.exp(-((t-.09)/.045)**2)*.55 + np.exp(-((t-.23)/.045)**2)*.48
drink = (noise(t,420,2600)*np.exp(-t*9)*.4 + np.sin(2*np.pi*(320+180*t)*t)*gulps*.45)
save("water_drink",drink)

t = time(2.8)
crickets = np.sin(2*np.pi*4100*t)*(0.5+0.5*np.sin(2*np.pi*16*t))*np.exp(-t*1.6)*.10
night_wind = noise(t,90,380)*np.exp(-t*.7)*.22
dawn_bird = t*0
for start_s,f0 in [(1.45,2150),(1.82,2580),(2.18,1940)]:
    x = np.maximum(t-start_s,0)
    mask = (t>=start_s) & (t<start_s+.24)
    dawn_bird += np.sin(2*np.pi*(f0+280*np.sin(x*26))*x)*np.sin(np.pi*np.clip((t-start_s)/.24,0,1))*mask*.28
save("night_dawn",night_wind+crickets+dawn_bird)
