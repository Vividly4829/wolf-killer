# Seasonal encounter audio

`santa_hoho.wav` is an original procedurally synthesized voiced “ho ho ho” effect.
The reproducible generator is `tools/build_santa_voice.py`. It uses no third-party
recordings or sampled voices.

`santa_discovery.wav` starts with that laugh, followed by a short bell arrangement
of **Jingle Bells** (James Lord Pierpont, 1857, public domain).
`sinterklaas_discovery.wav` plays **Zie ginds komt de stoomboot**, the traditional
melody also known as **Im Märzen der Bauer**, with an original synthesized reed
and bell arrangement. No modern recording or arrangement is sampled.

Reproduce both with `python tools/build_seasonal_discovery_audio.py` (NumPy).
They are mono PCM at 22050 Hz for positional playback. Santa's melody starts at
2.43 seconds, after the three voiced “ho” syllables; both cues play once on the
enemy's first visible engagement and do not loop.

Traditional melody provenance:
- https://collecties.kb.nl/collecties/kinderboeken/zie-ginds-komt-de-stoomboot
- https://www.liederenbank.nl/resultaatlijst.php?actie=melodienorm&lan=nl&sorteer=jaar&zoek=9421
- https://hymnary.org/tune/zie_ginds_komt_de_stoomboot_dutch

`creeper_hiss.wav` is an original synthesized 1.5-second rising fuse hiss.
Reproduce it with `tools/generate_creeper_hiss.py`; it uses generated noise,
not sampled game audio.
