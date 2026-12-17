# Contact effects

`foley_bank.gd` creates original nonmusical contact sounds from layered filtered
noise: heel/toe impacts, surface grit/crunch, cloth movement and gun mechanism
clicks. It contains no pitched oscillators, notes or accompaniment. Existing
music and gunshot assets are unchanged. Gunshots receive a quiet separate
mechanical layer without replacing their recorded/generated bank samples.

Four variants each cover wood, grass, snow and rock footsteps, landings and
body falls, plus jump cloth and mechanism clicks: 56 streams total. Native
startup prepares them once per process; split-screen worlds share 1.48 MB of
PCM. Preparation measured about 0.72 seconds; subsequent cached lookup about
0.7 microseconds. No synthesis occurs in ordinary contact playback.

Soundscape exposes `surface_at(world, point)`, `footstep(surface, intensity)`,
`footstep_at(point, surface, intensity)`, `jump(surface)`, `land(surface, impact)`
and `body_fall(point, surface, weight)`. Positional contacts are limited to 20 m
and the primary split-world listener. Each soundscape owns fixed pools of six
local and six spatial contact voices, separate from gunshots and dialogue.
Body falls have an 80 ms shared budget and local footfalls a 115 ms minimum.

`test_foley.gd` passes 16 checks for material classification, distinct waveforms,
shared caching, bounds, clean fades, level limits, pooling, culling and pause.
The exported effects-only audition is `qa/foley/contact-audition.wav`.
`preview_foley.gd` played the full 9.88-second preview through native WASAPI and
confirmed completion. Neither preview initializes game music or player saves.
