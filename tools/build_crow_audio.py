"""Original synthesized crow calls and wing noise; no recorded third-party audio."""
from pathlib import Path
import math, random, struct, wave
root=Path(__file__).resolve().parents[1]/'assets/audio'
rng=random.Random(716)
rate=22050
for name,length in [('crow_caw',.85),('crow_wings',.45)]:
    samples=[]
    phase=0
    filtered=0
    for i in range(int(rate*length)):
        t=i/rate
        noise=rng.uniform(-1,1)
        filtered=.72*filtered+.28*noise
        if name=='crow_caw':
            pitch=470-165*t+30*math.sin(t*43)
            phase+=pitch/rate
            voice=sum(math.sin(phase*2*math.pi*k)/k for k in range(1,7))
            envelope=min(1,t/.055)*max(0,1-t/length)**.55
            sample=(voice*.55+filtered*.6)*envelope*(.8+.2*math.sin(t*75))
        else:
            envelope=max(0,math.sin(t*math.pi*11))**3*max(0,1-t/length)
            sample=(noise-filtered)*envelope
        samples.append(sample)
    peak=max(map(abs,samples))
    with wave.open(str(root/(name+'.wav')),'wb') as out:
        out.setnchannels(1);out.setsampwidth(2);out.setframerate(rate)
        out.writeframes(b''.join(struct.pack('<h',int(s/peak*.72*32767)) for s in samples))
