# Windows build — 0.5.10

For high-refresh displays, try **Play-4K-Split.cmd** after extracting the ZIP. Choose your split mode in the usual menu. The launcher selects Vulkan with Godot’s Mobile renderer at full resolution, disables V-Sync, caps rendering at 150 FPS and enables Godot’s experimental separate render thread. Use **WolfIsland.exe** if you see crashes or visual glitches. Both modes use the desktop resolution.

Run `WolfIsland.exe --log-file split.log -- --benchmark-split --finale --4k` from the extracted folder for a short two-seat level 30 benchmark. Add `--rendering-method mobile --rendering-driver vulkan --render-thread separate --disable-vsync --max-fps 150` before `--log-file` to test the launcher settings. The SPLIT_BENCHMARK line reports frame time percentiles, maximum milliseconds and frames above 11.11 ms. The run uses temporary profiles and fixed cameras.

To record both guns firing and reloading in the level 30 stress test, run the following command in PowerShell from the extracted directory.

```powershell
.\WolfIsland.exe --rendering-method mobile --rendering-driver vulkan --render-thread separate --disable-vsync --max-fps 150 --log-file split.log -- --benchmark-split --finale --4k --guns --trace --seconds=30
```

The first 2.7 seconds are counted separately under `warmup_*`. The other statistics cover every main-loop interval from then to the end of the run. Add `--strict90` to return a failing exit code on even one miss in either period. The default run lasts 9 seconds including warm-up. The log reports the maximum interval and the count over 11.11 ms. The optional post-warm-up trace writes to `%APPDATA%\Wolf Island\split-trace.csv` after sampling. Each row includes elapsed time, interval, process callback time, the remaining engine and wait time, physics tick count and time inside physics callbacks. Timings are in microseconds. The remainder includes synchronization and engine work outside the callbacks. It does not measure GPU time directly. Add `--follow-boss` to keep both cameras aimed at the Horseman as he moves. The default fixed-camera test exercises replicated enemies and view models without shooting down the targets.

[WolfIsland-Windows-x64.zip](WolfIsland-Windows-x64.zip)

[Preview the updated wolves and bears](../../docs/media/Predators-0.5.2.mp4). Rainbow unicorns join the hunt on levels 8 through 29. Dodge sideways when the horn dips. New mounts, metalwork, uniforms, winter clothing and photographed surfaces are included. [Watch the animation reel](../../docs/media/Wolf-Island-0.5.0-bestiary.mp4).

The executable archive is tracked with Git LFS. Use the [direct download](https://github.com/Vividly4829/wolf-killer/raw/refs/heads/main/releases/windows/WolfIsland-Windows-x64.zip) or run `git lfs pull` in a checkout. All source assets needed to build from scratch are in regular Git.

For two players on one PC and a friend online, install this version on both PCs. Connect a controller and choose **2 LOCAL + ONLINE FRIENDS**. Press **RESUME** to play while hosting starts. Share **COPY INTERNET INVITE** from Player 1’s pause menu. Your friend pastes the complete link into **JOIN**.

If Cloudflare is slow, the game starts an independent LocalTunnel connection after eight seconds. The original address has a 30-minute DNS timeout. To skip Cloudflare entirely, choose local **2 PLAYERS** and select **USE BACKUP RELAY** from Player 1’s pause menu. The new route checks the host certificate against the invite and encrypts game traffic between PCs. No separate client, account or router setup is needed for the public relays.

**HOST LAN / VPN** is also available from the local pause menu. A friend on the same private network enters the displayed IP address in **JOIN**. [Play instructions and test results](../../qa/relay-update/README.md).

1. Download and extract the ZIP.
2. Double-click **WolfIsland.exe**.

Godot is not required. This is a Windows x64 build with the game data embedded in the executable. Keep the included engine and asset notices with it. Progress is saved separately in `%APPDATA%\Wolf Island`.

The build is unsigned. Version, source commit, file sizes and SHA-256 checksums are recorded in [build.json](build.json).

## Rebuild

Use Godot **4.8 Standard** and the matching Windows x64 export templates. Install templates through Godot's **Editor → Manage Export Templates**, or run `python tools/install_windows_templates.py` with Python and `requests` installed. The helper reads only the Windows templates from the official archive and validates each ZIP member.

From the repository root:

```sh
python tools/build_windows.py --godot /path/to/godot
```

This works on Linux and Windows with Godot 4.8 and its matching Windows templates. It validates import/export results, the precomputed navigation cache and the final ZIP, and records SHA-256 checksums. Raw output is in `build/windows-latest/`.

The original Windows-only wrapper is also available:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1
```

Pass `-Godot C:\path\to\Godot.exe` or set `GODOT_BIN` when the engine is not bundled or on PATH. The export preset excludes test tools and generated captures, while including the JSON maps and binary navigation layout required at runtime. Raw build output is in `build/windows/`; the distributable archive and checksum manifest are in this folder.

The Windows export workflow follows [Godot's export documentation](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html).

Navigation changes require regenerating `assets/navigation-edges.json` and `assets/navigation-layout.bin` with the matching engine before committing and building:

```sh
godot --headless --path . --script res://tools/bake_navigation_edges.gd
```

Both build scripts verify this cache before export. At runtime, mismatched or corrupt cache data falls back to live validation. Bump `SCHEMA` in `scripts/navigation_edge_cache.gd` when clearance semantics change.
