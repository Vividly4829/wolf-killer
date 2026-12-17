# Flying-enemy performance

The angel rig added its feathers, halo and sword after the ordinary model-batching pass. That left 64 mesh instances per angel, including 24 separate halo segments. Santa's articulated rig used 74 mesh instances because different colours remained separate draws within each joint.

`flyer_visuals.gd` bakes the opaque flat colours into vertex colours and combines geometry per articulated joint. The rigs now use 13 mesh instances per angel and 31 per Santa. Wings, character joints and all sixteen reindeer legs retain their separate animation transforms. The resulting meshes are shared between actors of the same species. Emissive or textured materials are excluded from this batching.

Flight sweeps reuse their shape and ray query objects. All collision checks, turning checks, attack warnings and hit checks remain active. Failed landing searches retry every 1.5–2 seconds, staggered across actors, instead of repeating up to 61 navigation searches every physics tick. Already landed bodies stop issuing zero-distance sweeps. Seasonal discovery stops checking sight after its one-time announcement.

## Measurement

The repeatable `tests/benchmark_flyer_swarm.gd` fixture displays 32 angels and 16 Santas with a fixed camera at 1280 × 720. It measures 4.5 seconds after 1.5 seconds of warm-up, with VSync disabled. The separate CPU measurement manually advances all 48 actors for 60 flight ticks. It does not load the island or any player save.

Godot 4.6.2, OpenGL Compatibility, Windows, NVIDIA GeForce RTX 3080:

| Metric | Before | After |
| --- | ---: | ---: |
| Draw calls | 3,232 | 912 |
| Mean frame rate | 61.9 FPS | 131.1 FPS |
| 95th percentile frame time | 37.6 ms | 14.8 ms |
| Flight CPU time per tick, 48 actors | 1.075 ms | 0.757 ms |
| Construction of all 48 actors | 592 ms | 482 ms |

This is a comparative swarm fixture, not a promise of those frame rates during full-island gameplay or split screen. Enemy population is unchanged. Raw measurements and a native visual check are in the local `qa/flyer-performance/` folder.

## Verification

- `test_flying_ai.gd`: 30 passing checks for complete attack cycles, retreat, cover, collision, safe turns, altitude limits, incapacitation, landing and client authority.
- `test_flying_island.gd`: 22 passing checks against the actual island, including attacks, house shelter and reachable ritual landings.
- `test_flyer_swarm_budget.gd`: 14 passing checks for mesh budgets, retained joints, query reuse, throttled unsuccessful searches and later successful descent.
- Native render inspected: angel feathers/halo and Santa's coloured sleigh, reindeer and character remain visible.

Example: `Godot --path . --windowed --resolution 1280x720 --disable-vsync --script res://tests/benchmark_flyer_swarm.gd`. The fixture and all listed regression tests use only in-memory or transient game state.
