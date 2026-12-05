"""Generate an original rising fuse hiss; no game sound samples are used."""
from pathlib import Path
import math
import random
import struct
import wave
rng = random.Random(261205)
rate = 22050
seconds = 1.5
samples = []
previous = 0.0
for i in range(round(rate * seconds)):
    t = i / rate
    noise = rng.uniform(-1, 1)
    hiss = noise - previous * .72
    previous = noise
    envelope = min(1, t / .035) * min(1, (seconds - t) / .025)
    rise = .18 + .12 * (t / seconds)
    flutter = .88 + .12 * math.sin(t * (65 + t * 38))
    samples.append(round(max(-.98, min(.98, hiss * rise * envelope * flutter)) * 32767))
path = Path(__file__).resolve().parents[1] / 'assets/audio/creeper_hiss.wav'
with wave.open(str(path), 'wb') as sound:
    sound.setnchannels(1)
    sound.setsampwidth(2)
    sound.setframerate(rate)
    sound.writeframes(struct.pack('<' + 'h' * len(samples), *samples))
print(path)
