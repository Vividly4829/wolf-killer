"""Check the delivered Gringe WAV against the visually verified 1888 score."""
from pathlib import Path
import importlib.util
import math
import unittest
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("gringe_score", ROOT / "tools/build_gringe_audio.py")
generator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(generator)

# Independent reference transcription: 1888 Peters score, printed pp.22-23,
# cello mm.2-5, then bassoon I mm.6-9. MIDI pitches, quarter-note durations.
# E#3 = MIDI 53; the natural signs then lower E to 52 and C# to C (48).
REFERENCE = (
    ((47, .5), (49, .5), (50, .5), (52, .5), (54, .5), (50, .5), (54, 1)),
    ((53, .5), (49, .5), (53, 1), (52, .5), (48, .5), (52, 1)),
    ((47, .5), (49, .5), (50, .5), (52, .5), (54, .5), (50, .5), (54, .5), (59, .5)),
    ((57, .5), (54, .5), (50, .5), (54, .5), (57, 1), (None, 1)),
) * 2


class HistoricalGringeCue(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with wave.open(str(ROOT / "assets/audio/gringe_march.wav"), "rb") as stream:
            cls.rate = stream.getframerate()
            cls.channels = stream.getnchannels()
            cls.width = stream.getsampwidth()
            cls.pcm = np.frombuffer(stream.readframes(stream.getnframes()), dtype="<i2")
        cls.samples = cls.pcm.astype(float) / 32767

    def test_exact_score_events(self):
        actual = tuple(tuple((None if pitch == "R" else generator.midi_pitch(pitch), length)
                             for pitch, length in bar) for bar in generator.SCORE_BARS)
        self.assertEqual(actual, REFERENCE)
        self.assertEqual(generator.BPM, 138)

    def test_delivered_pcm_is_current_render(self):
        self.assertEqual((self.rate, self.channels, self.width), (22050, 1, 2))
        self.assertEqual(len(self.pcm), math.ceil((32 * 60 / 138 + .08) * self.rate))
        expected = np.round(generator.render() * 32767).astype("<i2")
        self.assertTrue(np.array_equal(self.pcm, expected), "WAV must be rebuilt from the verified score")
        self.assertLess(np.max(np.abs(self.samples)), .90)
        self.assertGreater(np.sqrt(np.mean(self.samples ** 2)), .10)

    def test_wav_pitches_and_written_rests(self):
        beat = 60 / 138
        at_beat = 0
        checked_notes = 0
        for bar in REFERENCE:
            for pitch, duration in bar:
                start = at_beat * beat
                if pitch is None:
                    segment = self.samples[round(start * self.rate):round((start + duration * beat) * self.rate)]
                    self.assertEqual(float(np.max(np.abs(segment))), 0, "Written rests must contain no accompaniment")
                else:
                    # The first 100 ms lies inside every printed note's articulation.
                    segment = self.samples[round((start + .02) * self.rate):round((start + .12) * self.rate)]
                    spectrum = np.abs(np.fft.rfft(segment * np.hanning(len(segment)), n=65536))
                    dominant = np.argmax(spectrum) * self.rate / 65536
                    expected = 440 * 2 ** ((pitch - 69) / 12)
                    cents = 1200 * math.log2(dominant / expected)
                    self.assertLess(abs(cents), 10, f"Wrong pitch at beat {at_beat}: expected MIDI {pitch}")
                    checked_notes += 1
                at_beat += duration
        self.assertEqual(checked_notes, 52)
        self.assertEqual(at_beat, 32)


if __name__ == "__main__":
    unittest.main(verbosity=2)
