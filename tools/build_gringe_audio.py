"""Generate the original Gringe army entrance: boot/drum call and crooked march.

All notes, synthesis and arrangement are original; no sampled recordings.
"""
from pathlib import Path
import json
import math
import wave
import numpy as np

RATE = 22050
ROOT = Path(__file__).resolve().parents[1]


def build():
    beat = 60 / 128
    intro = 1.8
    length = intro + 32 * beat + .9
    data = np.zeros(math.ceil(length * RATE))
    rng = np.random.default_rng(4829)

    def mix(start, values):
        index = round(start * RATE)
        count = min(len(values), len(data) - index)
        if count > 0:
            data[index:index + count] += values[:count]

    def drum(start, accent=1):
        t = np.arange(round(.20 * RATE)) / RATE
        # A descending low drum, short boot impact, and dry snare rattle.
        hit = np.sin(2 * np.pi * (82 * t - 100 * t * t)) * np.exp(-t * 24)
        hit += rng.normal(0, .25, len(t)) * np.exp(-t * 44)
        mix(start, hit * .22 * accent * np.minimum(1, t / .003))

    def note(start, pitch, duration, gain, bell=True):
        t = np.arange(round((duration + .3) * RATE)) / RATE
        freq = 440 * 2 ** ((pitch - 69) / 12)
        if bell:
            tone = np.sin(2 * np.pi * freq * t) * np.exp(-t * 4)
            tone += .24 * np.sin(2 * np.pi * freq * 2.015 * t) * np.exp(-t * 8)
            envelope = np.minimum(1, t / .007)
        else:
            tone = np.sin(2 * np.pi * freq * t) + .25 * np.sin(2 * np.pi * freq * 3 * t)
            envelope = np.minimum(1, t / .025) * np.clip((duration + .09 - t) / .12, 0, 1)
        mix(start, tone * envelope * gain)

    for i in range(6):
        drum(.08 + i * .24, 1.25 if i in (0, 3, 5) else .7)
    # An original angular minor-key melody; the final bar closes the entrance.
    phrases = [
        [64, 67, 66, 64, 71, 70, 67, 66],
        [64, 67, 72, 71, 66, 67, 63, 64],
        [76, 74, 71, 72, 70, 67, 66, 63],
        [64, 71, 67, 66, 63, 66, 64, 64],
    ]
    for bar, pitches in enumerate(phrases):
        for i, pitch in enumerate(pitches):
            start = intro + (bar * 8 + i) * beat
            note(start, pitch, beat * .7, .25)
            drum(start, 1 if i % 2 == 0 else .50)
            if i % 2 == 0:
                note(start, [40, 47, 43, 47][i // 2], beat * 1.4, .11, False)
    data[-int(.3 * RATE):] *= np.linspace(1, 0, int(.3 * RATE))
    peak = np.max(np.abs(data))
    if peak > .90:
        data *= .90 / peak
    path = ROOT / "assets/audio/gringe_march.wav"
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1); output.setsampwidth(2); output.setframerate(RATE)
        output.writeframes(np.round(data * 32767).astype("<i2").tobytes())
    print(json.dumps({"file": str(path), "duration": len(data) / RATE,
                      "peak": float(np.max(np.abs(data))), "rms": float(np.sqrt(np.mean(data ** 2)))}))


if __name__ == "__main__":
    build()
