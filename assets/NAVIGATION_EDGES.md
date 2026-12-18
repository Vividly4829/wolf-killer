# Navigation edge validation

`navigation-edges.json` records unsafe custom edges in the assembled player and
enemy navigation graphs. It changes no source terrain, bridges, or house model.
The cache avoids repeating full bridge and coastal-seam verification at startup.

Each record has a SHA-256 fingerprint covering grid dimensions, spacing, origin,
heights, blocked samples, fine links, coastal samples, custom adjacency, bridge
planes, and the enemy exclusion outline/buffer. A separate checksum protects the
stored decisions. A missing, stale, or corrupt record uses live validation.
Graph connections, exclusions, and bridge changes invalidate loaded decisions.

`navigation-layout.bin` contains the two initial graphs and rebuilt bridge
approaches. Zstandard-compressed plain values keep bound callbacks and objects
out of the file. An input digest covers the map, coast, tower and edge records.
The loader verifies the payload and both graph fingerprints before use. Each
seat receives independent search buffers. The build checks the entire layout
against a fresh rebuild. Bump the schema in `navigation_layout_cache.gd` if
construction or serialization changes.

Regenerate deterministically using Godot 4.8 after navigation or island changes:

`godot --headless --path . --script res://tools/bake_navigation_edges.gd`

The same command with `-- --check` verifies the committed cache without writing
files. Bump `SCHEMA` in `scripts/navigation_edge_cache.gd` when movement or edge
clearance semantics change, then regenerate and run navigation regressions.
