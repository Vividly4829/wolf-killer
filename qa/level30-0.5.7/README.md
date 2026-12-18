# Wolf Island 0.5.7 frame timing

Both strict 90 FPS checks failed. The traces came from the extracted Windows release on the i9-10900K and RTX 3080, using the high-refresh launcher settings with dummy audio and an offscreen window. The workload uses two native 3840 × 1080 views, 31 spawned enemies, 55 replicated actors and shadows on. The cameras stand still or aim at the Horseman as he moves. Terrain, other players and vegetation can obscure him. Both seats exercise firing and loading animations without damaging the targets.

| Run | Average FPS | Misses after warm-up | Slowest after warm-up | Warm-up misses | Slowest warm-up |
| --- | ---: | ---: | ---: | ---: | ---: |
| 9 seconds, fixed | 148.88 | 18 / 939 | 20.894 ms | 8 / 379 | 38.305 ms |
| 30 seconds, tracking | 149.67 | 52 / 4087 | 15.617 ms | 10 / 386 | 43.460 ms |

CSV files cover main-loop intervals after 2.7 seconds. Warm-up totals are in the JSON files. These are engine timings, not display presentation timestamps. All 70 post-warm-up misses included a physics tick. The median physics callback time was 1.70 ms on tick frames and 3.10 ms on misses. In 36 misses process callbacks took the most time, in 31 the uninstrumented engine and wait interval was largest, and in 3 physics callbacks were largest. The residual includes synchronization, engine internals and scheduling. The data cannot isolate an individual driver wait.

Earlier diagnostic builds showed a repeatable 6.3–6.9 second burst with OpenGL, even without weapon effects or at half simulation speed. The Vulkan separate-thread path avoided that concentrated burst in repeated tests. Instrumented runs also isolated expensive escape scoring, wolf path searches and replication. Temporary per-script probes were removed before building the release.

See [benchmark instructions](../../releases/windows/README.md). Use `--seconds=9` for the fixed run and `--seconds=30 --follow-boss` for tracking. Include `--strict90` for a nonzero exit on any miss.
