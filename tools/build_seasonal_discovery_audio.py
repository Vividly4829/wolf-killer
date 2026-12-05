"""Original synthesized discovery cues; no external recordings or arrangements.

Melodies: James Lord Pierpont's Jingle Bells (1857), and traditional
Zie ginds komt de stoomboot / Im Maerzen der Bauer. Only the traditional melody
is used; the bell/reed timbres, accompaniment and mixing are generated here.
Santa's existing original synthetic laugh is preserved at the start of his cue.
"""
from pathlib import Path
import json
import math
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
RATE = 22050
OUT = ROOT / "assets/audio"


def frequency(note):
    return 440 * 2 ** ((note - 69) / 12)


def add_note(buffer, start, beats, pitch, beat, timbre, gain):
    duration = beats * beat
    t = np.arange(int((duration + .36) * RATE)) / RATE
    f = frequency(pitch)
    if timbre == "bell":
        value = sum(weight * np.sin(2 * np.pi * f * harmonic * t) * np.exp(-t * decay)
                    for harmonic, weight, decay in [(1, 1, 2.9), (2.01, .23, 5), (3.98, .09, 8)])
        envelope = np.minimum(1, t / .006)
    else:
        vibrato = .00018 * np.sin(2 * np.pi * 5.2 * t)
        value = sum(weight * np.sin(2 * np.pi * f * harmonic * (t + vibrato))
                    for harmonic, weight in [(1, 1), (2, .26), (3, .13), (4, .045)])
        envelope = np.minimum(1, t / .024) * np.minimum(1, np.maximum(0, duration + .09 - t) / .11)
    value *= envelope * gain
    begin = int(start * RATE)
    buffer[begin:begin + len(value)] += value[:max(0, min(len(value), len(buffer) - begin))]


def melody(notes, bpm, timbre, intro=None):
    beat = 60 / bpm
    offset = len(intro) / RATE + .18 if intro is not None else .06
    duration = offset + sum(length for _, length in notes) * beat + .65
    data = np.zeros(math.ceil(duration * RATE))
    if intro is not None:
        data[:len(intro)] = intro * .9
    cursor = offset
    for index, (pitch, length) in enumerate(notes):
        add_note(data, cursor, length * .89, pitch, beat, timbre, .29 if timbre == "bell" else .20)
        # Sparse original accompaniment supports the melody without burying the voice.
        if index % 4 == 0:
            add_note(data, cursor, length, pitch - 24, beat, "bell", .065)
        cursor += length * beat
    # A quiet mono reflection adds space while preserving true positional playback.
    delayed = int(.085 * RATE)
    data[delayed:] += data[:-delayed].copy() * .07
    tail = int(.16 * RATE)
    data[-tail:] *= np.linspace(1, 0, tail)
    peak = float(np.max(np.abs(data)))
    if peak > .91:
        data *= .91 / peak
    return data, offset


def write(name, samples):
    path = OUT / name
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes(np.round(samples * 32767).astype("<i2").tobytes())
    return {"file": name, "duration": len(samples) / RATE,
            "peak": float(np.max(np.abs(samples))), "rms": float(np.sqrt(np.mean(samples ** 2)))}


def build():
    with wave.open(str(OUT / "santa_hoho.wav")) as source:
        assert source.getframerate() == RATE and source.getnchannels() == 1 and source.getsampwidth() == 2
        laugh = np.frombuffer(source.readframes(source.getnframes()), dtype="<i2").astype(float) / 32767
    # Familiar refrain, with a tonic closing cadence instead of another repeated verse.
    jingle = [(76,1),(76,1),(76,2),(76,1),(76,1),(76,2),
              (76,1),(79,1),(72,1.5),(74,.5),(76,4),
              (77,1),(77,1),(77,1.5),(77,.5),(77,1),(76,1),(76,1),(76,.5),(76,.5),
              (79,1),(79,1),(77,1),(74,1),(72,4)]
    santa, melody_start = melody(jingle, 156, "bell", laugh)
    # Traditional single-line tune, transposed to C; not a modern arrangement.
    opening = [(67,1),(72,1),(72,1),(76,1),(74,1),(74,1),(77,1),(71,1),(71,1),(74,1),(72,2)]
    bridge = [(79,1),(74,1),(74,1),(79,1),(76,1),(76,1),(79,1),(77,1),(77,1),(79,1),(76,2)]
    sinterklaas, _ = melody(opening + opening + bridge + opening, 168, "reed")
    records = [write("santa_discovery.wav", santa), write("sinterklaas_discovery.wav", sinterklaas)]
    print(json.dumps({"santa_melody_start": melody_start, "cues": records}, indent=2))


if __name__ == "__main__":
    build()
