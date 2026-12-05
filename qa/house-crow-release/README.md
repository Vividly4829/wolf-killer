# House mobility and crow update — 5 December 2026

Engine: Godot 4.6.2 Standard. Focused gameplay tests use isolated/transient saves.

Verified checks:

- Crow flight/AI: 27 checks covering early encounter eligibility, caws/windup, fixed-direction dodgeable dives, bounded attack concurrency, swept wall collision, house/roof protection, shootable wings, ritual landing and clear-air spawn placement.
- Crow anatomy: 8 checks for bird organs, skeleton and X-ray framing.
- Real localhost crow ENet: 25 checks in two separate processes, including body and moving-wing bullet collisions, host damage authority, flight/pose/cues, health/death and perk synchronization.
- Existing seasonal encounters/integration: 31 and 42 checks. Santa, Sinterklaas/Piet, zombies, trolls, original boons, saved perks and completed-run wallet reset still pass.
- Real localhost seasonal ENet: 26 checks. Both processes exited 0.
- Existing enemy co-op regression: 13 checks, including successful return into the house.
- Navigation: 18 synthetic checks for connected goal selection, boundary recovery, sparse/deck crossings, exclusion enforcement and preservation of pending wolf searches while waiting or separating from packmates; 10 real-world checks verify all three bridge approaches, the 121,326-cell connected outdoor graph and actual movement around the house to the west and southwest landings.
- Existing real-game wolf behavior: werewolf pursuit reaches a bite/maul in 2.77 seconds; all 10 pack-roaming/encirclement checks and all 12 coastal-building exit cases pass. The exit fixture now targets the authored doorstep end on its actual deck height, avoiding a rounded sample on an overlapping crossing.
- House geometry: 39 checks for seven open physical doorways, removed furniture/fences and legacy rail fragments, preserved mesh attributes, and bed/wing/tower walking.
- Tower armory: 28 checks, including 433 actual player movement steps from spawn through the wing into the tower and back, torso/eye collision rays, tower-only shop access, removal of the old kiosk, seven retained outlying supply rooms, coffee support/healing and actual purchase/equipment/wallet behavior.

Rendered crow and tower-interior captures were inspected using OpenGL. Generated images and logs stay outside the release archive.

This validates local multiplayer. Public internet relay and native Windows execution are not re-tested in this Linux environment.

The longest tested west detour takes about 180 ms of total search CPU time, distributed over the shared per-frame budget; initial path planning can still take several seconds. Existing routes remain active during replanning.

The legacy `test_wolf_hunting.gd` fixture predates the existing co-op/group interfaces and ritual incapacitation rules. It is not a passing current-game suite; focused live-world movement checks above cover this change.

## Package verification

Windows x64 import/export completed with Godot 4.6.2. The ZIP passed CRC validation; its SHA-256 and embedded EXE hash match `releases/windows/build.json`. The exact embedded game pack started using the Linux Godot runtime from `/tmp`, outside the source checkout, and exited 0 without script/resource errors. This verifies packaged data, not native Windows execution. The archive has 17 files, including engine and asset notices, and contains no Blender source or planning documents.
