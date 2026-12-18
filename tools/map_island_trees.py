"""Run from wolf-island with Blender 5.2 --background --python tools/map_island_trees.py.
Matches the original exporter canopy buckets and navigation probes.
"""
import bpy, json, math
from collections import defaultdict
from pathlib import Path
p = Path.cwd()
(p / 'qa').mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(p.parent / 'model/as_is_today/Bremnesvegen_96.blend'), load_ui=False)
out = {}
from mathutils.bvhtree import BVHTree
from mathutils import Vector
grid = json.loads((p / 'assets/world.json').read_text())['grid']
for o in bpy.data.objects:
    if o.type != 'MESH':
        continue
    name = o.name
    if not name.startswith(('Woodland ', 'Existing birch |', 'Existing south lawn broadleaf |', 'Rear woodland transition 0')):
        continue
    key = name.split(' |')[0]
    tree = out.setdefault(key, {})
    if any((w in name for w in ('foliage', 'leaves', 'summer crown', 'canopy'))):
        v = [o.matrix_world @ x.co for x in o.data.vertices]
        if len(v) > 6000 and max((a.z for a in v)) - min((a.z for a in v)) > 2:
            clouds = defaultdict(list)
            for a in v:
                clouds[tuple((math.floor(b / 1.8) for b in a))].append(a)
            tree['clusters'] = []
            for c in clouds.values():
                if len(c) < 12:
                    continue
                x, y, z = [(min((a[i] for a in c)) + max((a[i] for a in c))) / 2 for i in range(3)]
                tree['clusters'].append([round(x, 4), round(z, 4), round(-y, 4)])
        else:
            tree['leaf'] = [[a.x, a.z, -a.y] for a in v]
    else:
        if 'trunk and branching boughs' in name and len(o.data.vertices) > 1000:
            dec = o.modifiers.new('Decimate', 'DECIMATE')
            dec.ratio = 0.25
        o2 = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        pts = [o2.matrix_world @ v.co for v in o2.data.vertices]
        if key.startswith('Woodland'):
            obj = BVHTree.FromPolygons([Vector((a.x, a.z, -a.y)) for a in pts], [f.vertices[:] for f in o2.data.polygons])
            cells = []
            for i, blocked in enumerate(grid['blocked']):
                h = grid['heights'][i]
                if not blocked or h is None:
                    continue
                x, z = [v + off * grid['cellSize'] for v, off in zip(grid['origin'], (i % grid['width'], i // grid['width']))]
                if any((obj.find_nearest(Vector((x, h + a, z)), 0.15)[0] is not None for a in (0.3, 0.7, 1.12))):
                    cells.append(i)
            tree['cells'] = cells
        tree['bark'] = [[a.x, a.z, -a.y] for a in pts]
(p / 'qa/tree_map.json').write_text(json.dumps(out))
print(len(out), sum((len(t.get('clusters', [])) for t in out.values())), [k for k, t in out.items() if 'leaf' in t])
