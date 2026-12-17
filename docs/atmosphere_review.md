# Native atmosphere review

The sky and terrain previously quantized lighting/noise into broad bands.
Daylight combined bright ambient illumination with near-white snow, clipping
the snow surface and hiding its shape. The environment now uses continuous
cloud density, ordinary smooth material lighting, restrained snow reflectance,
small distance-faded surface normals, and water normals with sky reflection.
Sun/moon direction follows the actual directional light. Night stars and the
existing synchronized aurora remain visible without the old purple cloud discs.

The shipped OpenGL compatibility renderer uses a single sky pass. No screen
refraction, volumetric clouds, new shadow passes or physics geometry are added.
The sky radiance map is bounded at 128 pixels with incremental updates. Season,
weather, visibility multipliers, precipitation limits and replication remain
the same; `test_dynamic_weather.gd` passes all 60 checks.

`tests/preview_atmosphere.gd` renders six identical static-world cameras at
1280x720, uncapped with VSync disabled, on the native compatibility renderer.
There is no game instance, music or save profile. Before/after screenshots and
frame measurements are under ignored `qa/atmosphere/`. These are scene-only
figures on the RTX 3080, not gameplay FPS or a claim about another computer.

| Scene | Before mean FPS | After warm-repeat mean FPS |
| --- | ---: | ---: |
| Autumn day | 178.5 | 215.3 |
| Winter day | 177.9 | 195.9 |
| Winter night | 172.3 | 188.4 |
| Northern lights | 287.6 | 330.5 |
| Summer coast | 228.9 | 265.3 |
| Overcast coast | 274.6 | 365.4 |

The first cold after-capture had a lower autumn result (154.4 FPS); the warm
repeat is recorded separately rather than hiding that startup variation.
Winter-day pixels with all RGB channels above 245 fell from 17.52% to 0.53%.
The remaining bright pixels chiefly belong to lamps and house highlights.

Run with Godot native rendering:
`--script res://tests/preview_atmosphere.gd -- --output=res://qa/atmosphere/review`.
