# Tower access release verification — 5 December 2026

Engine: Godot 4.6.2 Standard. Gameplay tests use isolated/transient saves.

Completed checks:

- 22 traversal fixtures: separate ground/upper surfaces, footprint boundaries, ladder entry/exit, bounded remote movement, recovery/reset, jump-aware corrections and support selection after downing.
- 52 house geometry checks: white facade, open connection to the west wing, every retained room and wing section, upper doorway, removed fences and preserved structural collision. Ten actual indoor walking routes use player movement and torso/eye collision rays, with exterior cells blocked so an outside detour cannot satisfy the check.
- 61 full-game tower checks over 2,020 input-driven movement steps: E/W/S and controller Y/stick ascent/descent, complete upper room and balcony circuit, edges, jump/landing, pause/reset/death/travel, empty-inventory visibility, sanctuary and floor-specific armory/coffee access.
- 31 split-screen checks: independent keyboard/controller climbs, simultaneous opposite-direction climbing, one hunter upstairs while the other visits the armory, synchronized avatars, pause/resume and isolated resets.
- 59 real ENet host/client assertions: joining while the host is upstairs, both hunters climbing, guest balcony and room traversal, upper-floor and ladder down/revive, delayed dismount packets, jump-aware corrections, stale life packets and invalid ladder/height/speed claims.
- Existing crow ENet regression passed all 25 assertions across host and client processes; the wallet/revive regression passed all 24 assertions.

Rendered white-house, upper-room and balcony captures were inspected using OpenGL. The approved Blender source and the ground-mob exclusion footprint are unchanged.

Windows release 0.2.2 was exported with Godot 4.6.2 from source commit `1823439ef0ba9eaf83d7853cc4c8399930306708`. Import/export completed without errors. ZIP CRC, version, PE executable header, archive/executable sizes and SHA-256 checksums passed; source Blender models and planning PDFs are excluded. The exported executable's embedded game pack started from `/tmp` using the matching Linux engine and exited cleanly after five frames, with no script/runtime errors. Build metadata and checksums are recorded in `releases/windows/build.json`.

Generated screenshots and logs are not included in the release archive. Native Windows execution and the public internet relay are not tested in this Linux environment.
