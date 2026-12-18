# Wolf Island 0.4.0 verification

Windows x64, Godot 4.8.stable.official.6b1d9928d, OpenGL Compatibility, GeForce RTX 3080.

## Performance

The two-player finale sample averaged **63.0 FPS** over 398 frames after warm-up. The 95th percentile frame took **26.28 ms**. The test started 31 threats and replicated 56 actors to the second seat. Both 1920 × 540 cameras used native pixels. This is a short local run with vsync disabled. It does not establish a minimum frame rate, WAN latency, or 4K performance.

Run the host and guest view benchmark from the repository root.

```powershell
godot --path . --windowed --disable-vsync --audio-driver Dummy --script res://tests/benchmark_split_hunt.gd -- --finale
```

The finale benchmark starts the campaign's real level 30 and moves the Horseman into view. Omitting `--finale` selects the holiday swarm. The [animation reel](../../docs/media/Wolf-Island-0.4.0-mobs.mp4) uses the Godot rigs in a staged winter clearing. It was recorded during development before the last gait and feather adjustments. Use `tests/film_winter_hunt.gd` at a fixed 30 fps to capture the current poses.

## Combat and travel

- The attack commitment suite covers the tell, missed turn, hit, recovery and mirrored approach lanes for three melee types. The pack suite exercises pack leadership, mauling, rewards and deferred completion.
- Mounted rigs, articulated wildlife, ground and flying combat, seasonal attacks, polar armor, movement smoothing, shot paths and split tower traversal were checked independently.
- A clean navigation rebuild verified 315,979 player edges and 315,918 enemy edges. The layout cache restored in 1.06 seconds and copied for a second seat in 0.19 seconds on this PC. Those times exclude graphics loading.

## Network scope

`python tools/run_mixed_websocket.py` passed 73 checks across five processes on localhost, including reserved seats, capacity rejection, rejoining and shutdown. Input poses have a 32 ms minimum send interval. Full world updates retain their 80 ms interval and backpressure. The 26-check unicorn ENet exercise covered host damage, remote state and cleanup. These tests do not simulate an intercontinental connection or certify competitive hit registration.
