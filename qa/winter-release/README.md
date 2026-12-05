# Winter release verification — 5 December 2026

Engine: Godot 4.6.2 Standard. Tests use isolated/transient saves.

Passed targeted suites:

- Seasonal encounters: Sinterklaas/Piet, Santa flight/presents/landing, zombie waves, ten 1,000-HP trolls, warning cues and all new replicas.
- Seasonal integration: five working ritual boons, saved perks, scaled anatomy, attack cues, current-HP authority, victory wallets and late rewards.
- Real localhost ENet: two separate processes verified enemies, presents, weather, perks, health, death and victory reset. Both exited 0.
- Expedition economy: all purchase prices audited against the previous commit; ordinary rewards, final wallet and backup reset, fresh-run payouts and paid purchases pass.
- Weather: 44 checks plus OpenGL screenshots for clear/rain/snow/fog/night.
- Cats/boats: domestic scale, no saddle/mount/RPC bypass, no boat entities/state/boarding.
- Revives: 60-second deadline, timely equipment retention, paid outdoor recovery with empty inventory, no duplicate charge or expiry bypass; separate-process ENet revival passed.
- Restored playtest limits: three-shot history and globally doubling angel arrivals across players.
- Tower house: 25 checks cover bed/wake/wing/tower-ground-floor reachability, five doorways, adjacent solid walls, armory placement, sanctuary and actual bed-to-exit walking. OpenGL screenshots reviewed.
- Updated October integration suite: compact HUD, target practice, slope movement, animal/weapon behavior and finale pass.

The legacy `test_progress.gd` still assumes obsolete 350-credit starts, 27 weapons and save version 2. Its assertions do not describe the current game; current save behavior is covered by the focused economy and revival suites above.

This run verifies localhost multiplayer. It does not re-test the public internet relay or execute the Windows PE binary natively on Windows.

## Package verification

Windows export and asset import passed with Godot 4.6.2. The ZIP passed CRC validation, and the embedded executable's SHA-256 matches `releases/windows/build.json`. The exact embedded game pack was launched using the Linux Godot 4.6.2 runtime from outside the source checkout and exited successfully without script/resource errors. This validates packaged resources; it is not native Windows execution.

The archive includes the engine and asset notices, but no Blender source or planning documents.
