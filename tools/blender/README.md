# Wolf Island Blender sources

Godot 4.6.2 loads the checked-in GLBs and shaders. Building or playing the game does not require Blender, MCP or an internet connection. The art was made with Blender 5.2.1 LTS. Open the GLBs in Blender for direct editing, or run the generators from the repository root to recreate the editable source scenes.

| Script | Artwork |
| --- | --- |
| `hunter.py` | Jointed hunter, gait keys and fitted clothing. Calls `portrait.py` for the head. |
| `wardrobe.py` | Four-player hats and hiking gear |
| `festival.py` | Snowman joints, mittens, knitwear, lantern, winter imp, beard, sleigh, ceremonial clothes and feathered wings |
| `interior.py` | Recovery bed, exterior timber details and root-legged woodland spirit |
| `wildlife.py`, `skinned_wildlife.py`, `mounts.py` | Animal rigs, fur, feathers, mounts, werewolf and armor |
| `armory_art.py`, `armory_hands.py`, `cabin_props.py` | Equipment, hands, table and cup |
| `natural_scenery.py`, `brush.py` | Surrounding crowns, understory and folded foliage |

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
