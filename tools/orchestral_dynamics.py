"""Generate slow gain automation for the unmodified Musopen recordings.

Run with Python, numpy and soundfile. Values in dB, one point every second.
Keep short attacks intact and leave generous room for game sounds.
"""
from pathlib import Path
import json

import numpy as np
import soundfile as sf

folder = Path(__file__).resolve().parents[1] / 'assets/audio/orchestra'
targets = {'home': -33, 'hunt': -35, 'danger': -30, 'battle': -26, 'boss': -25}
gains = {}
for cue, target in targets.items():
    with sf.SoundFile(folder / (cue + '.ogg')) as source:
        levels = []
        peaks = []
        for block in source.blocks(source.samplerate):
            levels.append(10 * np.log10(1e-10 + np.mean(block ** 2)))
            peaks.append(20 * np.log10(1e-5 + np.max(np.abs(block))))
    curve = []
    for i in range(len(levels)):
        # Bring up sustained soft passages without lifting the noise floor.
        window = levels[max(0, i-4):i+5]
        gain = .74 * (target - np.percentile(window, 70)) - 3
        curve.append(min(4, gain, -7 - max(peaks[max(0, i-1):i+2])))
    # Smooth in both directions to anticipate brass and percussion.
    for indices in [range(1, len(curve)), range(len(curve)-2, -1, -1)]:
        for i in indices:
            curve[i] = min(curve[i], curve[i-indices.step] + 1.8)
    gains[cue] = [round(float(v), 2) for v in curve]

(folder / 'dynamics.json').write_text(json.dumps(gains, indent=1) + '\n', encoding='utf-8')
