"""Render Grieg's 1888 score excerpt for the Gringe discovery cue.

Peer Gynt Suite No. 1, Op. 46, IV: In the Hall of the Mountain King,
melody only, measures 2-9 (cello, then bassoon I). No additional music.
See assets/audio/GRINGE_SCORE.md for the scanned score and transcription.
"""
from pathlib import Path
import json
import math
import wave
import numpy as np

RATE = 22050
ROOT = Path(__file__).resolve().parents[1]
BPM = 138  # The quarter-note metronome mark printed in the historical score.

# Written pitch, duration in quarter notes. R denotes the printed quarter rest.
# The first chord/rest bar is outside this excerpt. All pitches are untransposed.
# E#3 in m.3/7 is intentional; the following E3 and C3 have natural signs.
SCORE_BARS = (
    (("B2", .5), ("C#3", .5), ("D3", .5), ("E3", .5),
     ("F#3", .5), ("D3", .5), ("F#3", 1)),                         # m.2, cello
    (("E#3", .5), ("C#3", .5), ("E#3", 1),
     ("E3", .5), ("C3", .5), ("E3", 1)),                         # m.3
    (("B2", .5), ("C#3", .5), ("D3", .5), ("E3", .5),
     ("F#3", .5), ("D3", .5), ("F#3", .5), ("B3", .5)),         # m.4
    (("A3", .5), ("F#3", .5), ("D3", .5), ("F#3", .5),
     ("A3", 1), ("R", 1)),                                     # m.5
    (("B2", .5), ("C#3", .5), ("D3", .5), ("E3", .5),
     ("F#3", .5), ("D3", .5), ("F#3", 1)),                         # m.6, bassoon I
    (("E#3", .5), ("C#3", .5), ("E#3", 1),
     ("E3", .5), ("C3", .5), ("E3", 1)),                         # m.7
    (("B2", .5), ("C#3", .5), ("D3", .5), ("E3", .5),
     ("F#3", .5), ("D3", .5), ("F#3", .5), ("B3", .5)),         # m.8
    (("A3", .5), ("F#3", .5), ("D3", .5), ("F#3", .5),
     ("A3", 1), ("R", 1)),                                     # m.9
)
ACCENTS = ({4}, {0, 3}, set(), {0, 4})


def midi_pitch(written_pitch):
    note, octave = written_pitch[:-1], int(written_pitch[-1])
    semitone = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[note[0]]
    return (octave + 1) * 12 + semitone + (1 if "#" in note else 0)


def render():
    beat = 60 / BPM
    # Includes both written rests, followed by 80 ms of silence; no added cadence.
    data = np.zeros(math.ceil((32 * beat + .08) * RATE))
    at_beat = 0
    for bar_index, bar in enumerate(SCORE_BARS):
        for note_index, (pitch, beats) in enumerate(bar):
            if pitch != "R":
                duration = beats * beat
                # Pizzicato first, staccato reed second, as in the source parts.
                sounding = duration * (.90 if bar_index < 4 else .68)
                t = np.arange(round(sounding * RATE)) / RATE
                frequency = 440 * 2 ** ((midi_pitch(pitch) - 69) / 12)
                if bar_index < 4:
                    tone = sum(weight * np.sin(2 * np.pi * frequency * harmonic * t)
                               for harmonic, weight in ((1, 1), (2, .20), (3, .12)))
                    envelope = np.exp(-t * 7) * np.minimum(1, t / .004)
                    gain = .42
                else:
                    tone = sum(weight * np.sin(2 * np.pi * frequency * harmonic * t)
                               for harmonic, weight in ((1, 1), (2, .12), (3, .25), (5, .08)))
                    envelope = np.minimum(1, t / .012)
                    gain = .32
                envelope *= np.clip((sounding - t) / .018, 0, 1)
                if note_index in ACCENTS[bar_index % 4]:
                    gain *= 1.15
                start = round(at_beat * beat * RATE)
                data[start:start + len(t)] = tone * envelope * gain
            at_beat += beats
    return data


def build():
    data = render()
    path = ROOT / "assets/audio/gringe_march.wav"
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes(np.round(data * 32767).astype("<i2").tobytes())
    print(json.dumps({"file": str(path), "duration": len(data) / RATE,
                      "peak": float(np.max(np.abs(data))),
                      "rms": float(np.sqrt(np.mean(data ** 2))),
                      "score": "Grieg, Op.46 IV, C.F. Peters 1888, mm.2-9, melody only"}))


if __name__ == "__main__":
    build()
