# Photographic outdoor pass — Godot 4.8

Ground and cliffs use photographed CC0 Poly Haven albedo, OpenGL normal and
roughness maps. Grass, forest litter, slope rock and snow blend in world space.
The neighboring architecture alpha mask remains separate. Ground normal
smoothing changes no vertex positions, indices, collision or navigation data.
The sky combines a photographed HDR panorama with the existing weather,
moon, stars and synchronized aurora. A seamless wind-spectrum normal field
baked in Blender adds short-wave detail to the water without runtime simulation.

Four shared Blender tree meshes replace hundreds of baked crown copies across
the same 850 authored placements. Spatial MultiMeshes cull groups of trees.
Photographed alpha-tested needle and leaf patches replace solid leaf panels;
deciduous leaves disappear in winter. The same small photographic shrub mesh
replaces ground-cover geometry without changing its RNG sequence or navigation
patches. Small noncolliding red shrub stems from the original island are replaced
at their measured root positions. The original source GLB remains byte-identical.

Provenance, adaptations and source URLs are in
`assets/environment/nature/CREDITS.md` and `sources.json`. The game makes no
network requests for these assets. `tools/prepare_nature_textures.py` prepares
the photographs; `tools/blender/natural_scenery.py` builds the foliage meshes;
`tools/blender/ocean_surface.py` bakes the original ocean normal texture.
Blender working files stay under ignored `qa/` directories.

The 21 imported textures occupy approximately 14.1 MB when ZIP-compressed.
Tree and shrub source libraries are 352 KB and 13 KB; the surroundings GLB
shrinks from 10.4 MB to 6.24 MB. Texture imports use mipmaps and VRAM compression;
alpha coverage is preserved for foliage. Source photographs total 8.37 MB.

Validation on Godot 4.8:

- 27 photographic resource, geometry and instancing checks.
- Protected source/buffer checks for all nine ground, rock and timber buffers.
- 90 additive-world/collision checks and 60 dynamic-weather checks.
- Native 1280×720 day, winter, night, aurora and coast views under
  `qa/photographic-nature/final/`, with clean rendering logs.
- Two-seat diagnostic benchmark: 96.1 FPS, p95 16.3 ms, 25 replicas on RTX 3080.
  This is a local controlled workload, not a claim about all hardware or Internet
  connections. The native scene-only cameras ranged from 160 to 377 FPS.

An isolated shutdown investigation ruled out the weapon-smoke singleton. Clearing
the original menu world's sky material and completing one rendering frame before
destroying that world eliminated two 87,380-byte OpenGL texture warnings during
the split-screen transition. The split-session owner integrates that cleanup.
