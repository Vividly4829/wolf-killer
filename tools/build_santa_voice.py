"""Original synthesized Santa laugh; no third-party voice recording or likeness.
Three breathy /ho/ syllables, declining pitch, and a quiet pair of sleigh bells.
"""
from pathlib import Path
import math
import random
import struct
import wave
rng = random.Random(1225)
rate = 22050
samples = [0.0] * int(2.25 * rate)
for syllable, start in enumerate((.08, .73, 1.38)):
    phase = 0.0
    for i in range(int(.57 * rate)):
        t = i / rate
        pitch = (108 - syllable * 6) * (1 + .07 * math.sin(t * 9))
        phase += pitch / rate
        # Rounded /o/ vowel formants with a noisy initial H and a voiced tail.
        value = 0.0
        for harmonic in range(1, 41):
            freq = pitch * harmonic
            weight = sum(strength * math.exp(-.5 * ((freq-center)/width)**2)
                         for center, width, strength in ((490, 90, 1), (870, 120, .65), (2500, 260, .14)))
            value += math.sin(phase * harmonic * 2 * math.pi) * weight / harmonic
        breath = rng.uniform(-1, 1) * math.exp(-t * 35) * .17
        envelope = min(1, t/.035) * min(1, (.57-t)/.13) * (1 - .25*t)
        samples[int(start * rate) + i] += (value * 2.7 + breath) * envelope
for start in (.0, .4, 1.1, 1.8):
    for i in range(int(.25 * rate)):
        t = i / rate
        bell = sum(math.sin(2*math.pi*f*t) for f in (1800, 2473, 3107))
        samples[int(start*rate)+i] += bell * math.exp(-t*24) * .025
peak=max(map(abs,samples))
out=Path(__file__).resolve().parents[1]/'assets/audio/santa_hoho.wav'
with wave.open(str(out), 'wb') as wav:
    wav.setnchannels(1); wav.setsampwidth(2); wav.setframerate(rate)
    wav.writeframes(b''.join(struct.pack('<h',int(max(-1,min(1,s/peak*.85))*32767)) for s in samples))
