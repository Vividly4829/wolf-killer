# Wolf Island 0.3.0 testing

Windows x64, Godot 4.6.2 stable, Blender 5.2.1 LTS. The game uses imported GLBs and the compatibility renderer. The [art pipeline](../../tools/blender/README.md) describes the editable sources. A local Blender MCP smoke test listed 13 tools and read a live scene. The game has no MCP dependency.

## Movement, visuals and inventory

- 1,283 uphill and downhill samples passed in the shipped terrain. The movement minimum on supported slopes rose from 28% to 55% of normal speed.
- In the tree sweep test, 119 of 120 previously obstructed samples were clear to flyers. One also intersected solid geometry. All 67 building and terrain controls remained blocked. Ordinary collision rays still intersected all 120 tree samples.
- 264 bridge checks and the independent player and enemy navigation field checks passed. In one run graph preparation took 12,950 ms for the first world and 240 ms for the next one. This measures navigation initialization alone.
- 106 actor checks, 203 native control checks, 739 equipment visual checks, 153 equipment attachment checks, 194 model cache checks and 52 fall and recoil checks passed. Fall tests used 20, 60 and 144 FPS steps. The contact audio tests cover 56 cached effects. [Audio notes](../../docs/contact_audio.md)
- The inventory tests passed for solo, paid revival, local co-op and separate ENet processes. The first death halves the weapon collection immediately. Duplicate death messages and teammate rescue cannot charge a second loss. The starter survives. A later death can charge another loss.
- Updated older test scenes to use the current cabin footprint, reachable revive points, new inventory rules, supported bridge surfaces and current weapon catalog. The actor fixture uses the encounter test's existing time limit after first contact. Headless checks skip mouse capture, which was tested in native Godot.

## Co-op

The two-seat host test passed 77 local gameplay checks. The mixed WebSocket run passed 73 checks, including two remote players, capacity, rejoin and routing. The snapshot tests passed 17 checks.

A local proxy simulated 250 ms round-trip time and 64 KiB/s in each direction. During the 40-enemy burst, a reliable action arrived in 146 ms on the final run, down from 5,756 ms with the original world updates. The 95th percentile world-update delay was 167 ms versus 10,648 ms. This does not measure a connection to Belgium, public relay availability or a particular home network. [Method and earlier measurements](../../docs/network_performance.md)

## Rendering

Native Windows OpenGL on a GeForce RTX 3080, with VSync disabled. The table records two development runs after the navigation changes. World conditions and enemy placement can vary. Lighting, ground cover and costume finishes were further refined for release.

| Workload | Resolution | Mean FPS | 95th percentile frame time |
| --- | --- | --- | --- |
| Wave 27 | 1920 × 1080 | 103 / 100 | 18.4 / 18.3 ms |
| Wave 30 with 20 wolves and 11 or 12 other threats | 1920 × 1080 | 87 / 53 | 25.6 / 43.0 ms |
| Two local views and 16 additional enemies | 1920 × 1080 total | 62 / 69 | 23.3 / 20.6 ms |
| 32 angels and 16 Santas | 1280 × 720 | 112 / 108 | 16.9 / 16.3 ms |

The isolated swarm used 16 meshes per angel and 22 per Santa, including four animated reindeer per sleigh. The boss fight remains the most variable workload. Averages do not guarantee minimum frame rates on this or other hardware. [Scenery measurements](../../docs/atmosphere_review.md)

## Release validation

The Windows packaging script checks import errors, deterministic player and enemy navigation, export success and archive CRC. The extracted executable is checked against the release manifest and run in its disposable QA mode. The [manifest](../../releases/windows/build.json) records the source revision, executable and ZIP checksums.

Both the headless and native OpenGL runs of the extracted release returned exit code 0 and reached `VISUAL_QA_COMPLETE`. The native run produced eight captures, from the menu through the store. The initial mission was a deer hunt, so the packaged smoke run had no wolves. The separate level 30 and pack tests exercised the wolves.
