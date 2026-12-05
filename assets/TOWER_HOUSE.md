# Tower house game asset

`tower-house.glb` contains the selected timber lighthouse remodel: a narrow west
wing, glazed octagonal tower, retained main house and open terrace without a pergola.
It was exported from the owner's remodel model for inclusion in Wolf Island.

`tower-house.json` records the source model's SHA-256 and game navigation data.
The source model and planning documents are not included. Runtime door openings
and ground-floor navigation adapt the architectural model for gameplay.

The game export omits decorative railings and glass terrace screens, loose
furniture, kitchen cabinets, and door leaves. Structural walls, fixed windows,
floors, the stove, and the recognizable tower remain. The recovery bed and
tower armory shelf are game fixtures. The metadata also includes the actual
house-and-terrace footprint used to keep enemies outside this area.

The retained house uses the same white weatherboard paint as the remodel. An
open connecting doorway joins it to the west wing, and `room_targets` records
the retained rooms, the full west wing, and the ground-floor tower armory.
The exterior ladder reaches the upper lantern at 7.30 m. Its east glass facet
has an open entrance; a 35 cm extension to the existing shoulder creates a
complete balcony walking circuit. `upper_floor` and `ladder` describe this
separate playable level, preserving the ground navigation and enemy exclusion.
These are game-only adaptations; the approved source model remains unchanged.

Re-export with `tools/export_tower_house.py` and the source Blender model.
