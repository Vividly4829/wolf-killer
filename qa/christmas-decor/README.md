# Christmas decorations in Wolf Island 0.2.8

Godot 4.6.2 on Windows ran 214 checks across six suites without a failure.

| Headless test in `tests/` | Checks | Coverage |
| --- | ---: | --- |
| `test_christmas_decor.gd` | 18 | Both buildings inside and out, nine doorway clearances, ladder and landings, collision and rendering limits |
| `test_tower_house.gd` | 52 | Connected rooms, entrances, recovery bed and sanctuary |
| `test_tower_armory.gd` | 28 | Walking routes, shop, coffee and signs |
| `test_tower_access.gd` | 61 | Upper floor, balcony circuit, climbing and recovery |
| `test_tower_split.gd` | 33 | Decorations in both local worlds, separate keyboard and controller movement, simultaneous climbing |
| `test_tower_traversal.gd` | 22 | Floor and ladder transitions, corrections and resets |

The decorations use 20 static mesh batches and two short-range lights. The player and enemy navigation caches both verified unchanged.

## Inspect the scenery

From the project root, run the following with a graphical display and a Godot executable on your path.

```sh
godot --path . --rendering-method gl_compatibility --script res://tests/preview_christmas_decor.gd
```

This renders 33 PNGs into this directory without opening a player profile. To repeat a single view, append `-- --phase=night --view=11_terrace`. Other useful angles are `06_lantern_interior`, `07_tower_armory`, `09_cabin_entrance_interior` and `14_waking_up`.
