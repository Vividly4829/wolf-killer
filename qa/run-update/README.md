# Wolf Island 0.2.5 validation

Implemented in a fresh checkout of `Vividly4829/wolf-killer`, based on 0.2.4 commit `05dca59`. The older `../godot` project was not modified.

## Gameplay and multiplayer

- `test_run_resources.gd`: four local seats; new-run, wipe and completion resets in runtime, save and backup; once-per-life half-stack loss; free and paid resurrection; subsequent deaths; Continue; explicit starting credits; stale-profile rejection.
- `run_resources_network.py`: separate host/client ENet processes; stale joining profile cleared; 11 → 5 → 2 stacks across death/resurrection; duplicate down notification; wipe restart; victory and late rewards.
- `test_continue_wallet.gd` and `test_supernatural_update.gd`: Continue and power scaling regression coverage.
- `test_dark_ritual.gd` and `test_devil_ritual.gd`: all-boon live modifiers, ritual completion, per-hunter earnings and status descriptions. Related legacy scaling expectations were updated.
- `test_gringe.gd`: Gringe identity, health, model batching, warned attacks, shelter, client authority, distinct consumed boon and discovery music. The current release uses the [historical Grieg excerpt](../../assets/audio/GRINGE_SCORE.md).
- `test_seasonal_discovery_audio.gd`: one-time discovery cues, pause/reset behavior and split-screen audio deduplication.
- `run_gringe_horseman_network.py`: both new enemies, attack poses, HP, deaths, Gringe power and one shared march; real Horseman weapon hit and shot-report delivery to the remote player.
- `test_headless_horseman.gd`: one boss for 1–4 hunters, no phantom head, 2,400 HP, warned committed gallop, dodge/recovery, one contact per charge, walls, shelter and host authority.
- `test_horseman_slopes.gd` and `test_horseman_island_slopes.gd`: the full mounted collision box follows uphill, downhill and cross-slope ground, still stops at walls, and gallops on the actual island terrain.
- `test_horseman_slopes.gd`: 13 checks for full gallops on 5°/15° uphill/downhill and ±10° cross-slopes, plus full mounted-length wall blocking uphill. The mounted sweep follows the supporting surface normal without reducing its width or length.
- `test_horseman_island_slopes.gd`: four checks for clear uphill/downhill gallop movement on the actual island terrain.
- `test_headless_finale.gd`: actual wave 30 creates 31 objectives; the Horseman remains required after all other kills; ordinary weapon resolution and mounted shot review; its death triggers victory and clears resources.

The native `preview_run_enemies.gd` render was inspected for the mounted headless rider and Gringe appearance. The local image is `new-enemies.png` in this folder.

## Flying performance

The fixed 32-angel/16-Santa scene drops from 3,232 to 912 draw calls. On this machine's RTX 3080, mean FPS increased from 61.9 to 131.1; p95 frame time decreased from 37.6 to 14.8 ms. These are comparative fixture results, not a full-island or split-screen FPS guarantee.

All 66 checks across `test_flying_ai.gd`, `test_flying_island.gd`, and `test_flyer_swarm_budget.gd` passed. [Detailed measurements](../../docs/flyer_performance.md) describe the fixture and optimizations.

Tests used isolated/transient profiles. Online validation used real localhost ENet processes, not the public internet relay or physical controllers.

## Windows package

`tools/build_windows.py` successfully imported resources, verified the navigation cache, exported Windows x64, and checked every ZIP member's CRC. The source commit is `18e0797`; `releases/windows/build.json` records SHA-256 checksums. The exported executable reports version `0.2.5.0` and completed a headless startup smoke check with exit code 0 and no script/runtime errors. Forced smoke-test shutdown emitted Godot's ObjectDB cleanup warning; the log is `qa/release/export-smoke.log`.
