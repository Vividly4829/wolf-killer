# Wolf Island Blender sources

Godot 4.8 loads the checked-in GLBs and shaders. Building or playing the game does not require Blender, MCP or an internet connection. The art was made with Blender 5.2.1 LTS. Open the GLBs in Blender for direct editing, or run the generators from the repository root to recreate the editable source scenes.

### Bestiary workflow

For the predators alone, pass `-- --bears` to `wildlife.py` and `-- --wolf` to `skinned_wildlife.py` after the Blender script path. `barding.py` builds the bear mouth and engraved plates. Capture the current reel by appending `-- --shot=arctic,timber,pack,grizzly,bears` to the Godot preview command.

The wildlife and mount generators use `fauna.py` for voxel remeshing, skin weights, fur direction and surface details. Rebuild `skinned_wildlife.py` for the deer, wolf and mink. The costume generators use `trimmings.py` and the walk poses in `hunter.py`. Run `character_costumes.py`, `character_finish.py` and `interior.py` when changing the wardrobe and equipment.

After importing, run Godot with `--fixed-fps 30 --script res://tests/film_bestiary.gd` to capture the 21 staged encounters. Frames go into `qa/realism/bestiary`. Append `-- --proof` for two frames per scene.

| Script | Artwork |
| --- | --- |
| `hunter.py` | Jointed hunter, gait keys and fitted clothing. Calls `portrait.py` for the head. |
| `wardrobe.py` | Four-player hats and hiking gear |
| `festival.py` | Snowman joints, mittens, knitwear, lantern, winter imp, beard, sleigh, ceremonial clothes and feathered wings |
| `interior.py` | Recovery bed, exterior timber details and root-legged woodland spirit |
| `wildlife.py`, `skinned_wildlife.py`, `mounts.py` | Animal rigs, fur, feathers, mounts, werewolf and armor |
| `armory_art.py`, `armory_hands.py`, `cabin_props.py` | Equipment, hands, table and cup |
| `natural_scenery.py`, `ocean_surface.py` | Coastal trees, shrub clusters, folded foliage and sea normals |
| `character_costumes.py`, `character_finish.py` | Period equipment, seasonal outfits, fitted armor, cloth relief, snow crust and facial detail |
| `unicorn.py` | Skinned rainbow patrol and dark combat mount with bridle and saddle |
| `harbour.py` | Timber profiles, piers, lamps, travel towers, trim, mushrooms, ammunition and stove parts |

Run `character_finish.py` after updating the underlying character generators. Run `unicorn.py` after `mounts.py` to keep the fitted mount. The scripts in [photographic nature](../../docs/photographic_nature.md) and `tools/prepare_lighthouse_textures.py` prepare the shared environment maps.

Use the following command for a single asset group, replacing the script name as needed.

```powershell
blender --background --factory-startup -noaudio --python-exit-code 1 --python tools/blender/festival.py
godot --headless --path . --editor --import --quit
```

The first portrait bake downloads the [CC0 source files](../../assets/models/CREDITS.md) into the ignored `build/blender` directory and checks their SHA-256 digests. The Blender generators that use `sculpt.py` also save their editable scenes there. Keep the directory's `.gdignore` file to prevent Godot from importing Blender work files.

For the equipment finish pass, start with the game's visual interchange. The retained joint names are used by the first-person and multiplayer animations.

```powershell
godot --headless --path . --script res://tools/blender/export_armory_source.gd
blender --background --factory-startup -noaudio --python-exit-code 1 --python tools/blender/armory_art.py
```

Run the import command again after changing any GLB. Preserve the adjacent import settings, which include Godot's generated levels of detail. The original island and tower geometry still supply the gameplay collision surfaces. Visible details stay separate so a clothing change or modeled timber seam cannot change player clearance.

### Northern armory

Run these from the project root to regenerate the 29 firearm finishes and shared loading props. The source export preserves Godot's numbered slots, sights and action pivots. The finish pass adds geometry in those slots so the existing view and world models can share meshes.

```
godot --headless --path . --script res://tools/blender/export_armory_source.gd
blender --background --factory-startup --python tools/blender/armory_art.py -- --guns
blender --background --factory-startup --python tools/blender/armory_props.py
godot --headless --path . --editor --import --quit
godot --path . --script res://tools/render_weapon_icons.gd
godot --path . --fixed-fps 30 --script res://tests/film_firearms.gd
godot --path . --fixed-fps 30 --script res://tests/film_first_person.gd
```

The last two commands write silent JPEG sequences under `qa/armory-art/north`. Use `-- --guns=1,7,12` with the studio script for a subset. The release benchmark accepts `-- --benchmark-split --finale --4k --guns` to exercise both view models while leaving the boss alive.
