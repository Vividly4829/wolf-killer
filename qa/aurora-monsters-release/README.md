# Northern lights and monster encounter checks — 5 December 2026

Engine: Godot 4.6.2 Standard. Tests use isolated/transient saves.

- 60 weather assertions passed: all six conditions remain reachable, auroras are selected only on ordinary nights, blood-moon precedence, synchronized/wrapped animation phase, daylight and rain suppression, and existing precipitation/shelter behavior.
- 28 focused pumpkin combat checks passed: warning and fixed-direction dodge, bounded rush speed/distance, single-contact damage, remote-player damage, thin-wall collision sweep, house exclusion, shelter cancellation, knockdown/incapacitation, pause/client authority, head hits and one-time rewards.
- 39 assertions passed across two real ENet processes: level-3 encounter with two 240-HP enemies, warning/rush replication, guest shooting and humanoid X-ray, remote sacrifice, persistent Harvest Mending perk, 1.8-second bandaging, one-time 35-credit reward and shooter ledger, dead collision removal, synchronized aurora and daytime suppression.
- 48 full-game/split-screen assertions passed: both encounters under aurora, separate sky materials, shelter and upper-tower target exclusion, shooter credit, one-time payouts, real guest sacrifices, default/first/second-stack bandage timing and treatment, status text and profile restoration, synchronized creeper warning, fuse cancellation and one explosion per viewport, both perks together, and environmental wolf mission credit without hunter rewards. Upper-floor and ground-floor tower jump clearance also passed. Actual-island and split-screen captures were inspected.
- 32 focused creeper checks passed: proximity fuse, retreat/cover/shelter cancellation, white flashing/swelling, pause/client authority, disabling shots, block-head anatomy, one-shot host/peer blast, distance falloff, environmental splash damage and reward suppression.
- 50 assertions passed across two real ENet processes for creepers: level-4 encounter, synchronized fuse/hiss/flash, retreat cancellation, cover/falloff, one explosion, spent visibility and no self-detonation payout, remote shooting and block X-ray, sacrifice and persistent Blast Ward, and actual grenade damage with and without the perk. Host and guest blast injury behavior matches.

Northern-lights, pumpkin and creeper model OpenGL renders were visually inspected. Generated images and logs are excluded from the downloadable archive.

Windows release 0.2.3 was exported with Godot 4.6.2 from source commit `0b3f79984fd64d815aa477f3bda8f758a91f967a`. Import/export completed without errors. ZIP CRC, version, executable PE header, sizes, included notices and archive/executable SHA-256 checksums passed. The executable's embedded game pack started from `/tmp` using the matching Linux engine and exited cleanly after five frames, with no script/runtime errors. Build metadata and checksums are recorded in `releases/windows/build.json`.

Native Windows execution and the public internet relay are not tested in this Linux environment.
