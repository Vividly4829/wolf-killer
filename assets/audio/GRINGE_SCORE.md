# Gringe discovery cue: historical score excerpt

`gringe_march.wav` renders the melody from **Edvard Grieg (1843-1907),
Peer Gynt Suite No. 1, Op. 46, IV, "In the Hall of the Mountain King"**.
The score was published by C.F. Peters, Leipzig, in **1888**, plate **7188**.
This historical composition and edition are public domain and over 95 years old.

## Source verification

- [IMSLP edition catalogue](https://imslp.org/wiki/Peer_Gynt_Suite_No.1,_Op.46_(Grieg,_Edvard)) identifies the 1888 Peters first edition, plate 7188, as public domain, including its later facsimile reprints.
- [Historical score scan and catalogue](https://brevemusiccollective.com/score/grieg-peer-gynt-mountain-king/) attributes the score to Grieg, Peters, 1888.
- [Scanned score PDF](https://brevemusiccollective.com/files/bmc/public/scores/e0/e0d919a564fe2658a733d5c852e0ccbd56e22d73ee26c832ce339caef4fb0020.pdf), PDF pages 1-2 (printed pages 22-23). SHA-256: `e0d919a564fe2658a733d5c852e0ccbd56e22d73ee26c832ce339caef4fb0020`.
- Verified visually against the scanned notation on 17 December 2026, including the E-sharp and subsequent natural signs. The later scan/reprint is a reproduction of the historical engraving; no modern arrangement or recording is used.

## Excerpt and rendering

The cue uses **measures 2-9**, counting the initial fermata chord/rest as measure 1.
It follows the cello melody in measures 2-5 and bassoon I melody in measures 6-9,
in the original B minor key and written register. The printed tempo is
**quarter note = 138**. Pitch names below use scientific notation (middle C = C4);
numbers are durations in quarter notes. `R` is a rest.

| Measure | Part | Exact pitches and durations |
| --- | --- | --- |
| 2 | Cello | B2 1/2, C#3 1/2, D3 1/2, E3 1/2, F#3 1/2, D3 1/2, F#3 1 |
| 3 | Cello | E#3 1/2, C#3 1/2, E#3 1, E3 1/2, C3 1/2, E3 1 |
| 4 | Cello | B2 1/2, C#3 1/2, D3 1/2, E3 1/2, F#3 1/2, D3 1/2, F#3 1/2, B3 1/2 |
| 5 | Cello | A3 1/2, F#3 1/2, D3 1/2, F#3 1/2, A3 1, R 1 |
| 6 | Bassoon I | Same pitches and durations as measure 2 |
| 7 | Bassoon I | Same pitches and durations as measure 3 |
| 8 | Bassoon I | Same pitches and durations as measure 4 |
| 9 | Bassoon I | Same pitches and durations as measure 5 |

This is a melody-only adaptation: the initial chord/rest and the other orchestral
parts are omitted. Pizzicato and staccato are represented by short synthesized
plucked and reed-like timbres, with the printed melodic accents. There are no added
notes, drums, accompaniment, transpositions, repetitions, or closing cadence.
The two statements already occur consecutively in the source score. The excerpt
retains its written rests, followed by 80 ms of silence, for a duration of about
13.993 seconds. The mono 22,050 Hz PCM rendering contains no sampled recording.

Rebuild with `python tools/build_gringe_audio.py`. Verify the delivered WAV's
pitches, rests, timing, and deterministic regeneration with
`python tests/test_gringe_score.py`. The existing discovery event, bounded voice
pool, pause behavior, intro notice, and Gringe power are unchanged.
