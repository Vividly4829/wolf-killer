"""After map_island_trees.py, run from wolf-island with Python, NumPy and SciPy.
Match source trees to batched triangles and canopy records. Rebuild navigation
with tools/bake_navigation_edges.gd after changing the retained set.
"""
import struct, json, numpy as np, collections
from pathlib import Path

def glb(path):
    raw = Path(path).read_bytes()
    size = struct.unpack_from('<I', raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    data = raw[28 + size:]

    def get(i):
        a = doc['accessors'][i]
        v = doc['bufferViews'][a['bufferView']]
        return np.frombuffer(data, dtype={5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']], count=a['count'] * {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']], offset=v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(a['count'], -1)
    return (doc, get)
d, get = glb('assets/island-realistic.glb')
from scipy.spatial import cKDTree
trees = json.load(open('qa/tree_map.json'))
keys = list(trees)

def coords(typ):
    arr = [(v, k) for k, t in enumerate(trees.values()) for v in t.get(typ, [])]
    return (cKDTree([a for a, b in arr]), np.array([b for a, b in arr]))
bark, ids = coords('bark')
leaf, lids = coords('leaf')
crowns, cids = coords('clusters')
palette = np.array([[19, 17, 11], [48, 27, 14], [168, 173, 156], [87, 43, 19]]) @ [65536, 256, 1]
keep = {f'Woodland {n:02d}' for n in [1, 2, 4, 6, 12, 21, 23, 27, 40, 42, 53, 58]}
keep_ids = [keys.index(k) for k in keep]
world = json.loads(Path('assets/world.json').read_text())
canopies = json.loads(Path('assets/foliage/canopies.json').read_text())['clusters']
distance, index = crowns.query([a['center'] for a in canopies])
assert distance.max() == 0 and len(set(index)) == len(canopies) == 1861
saved_clusters = np.nonzero(np.isin(cids[index], keep_ids))[0].tolist()

def face_ids(v):
    x, y, z = np.floor(v.astype('float64').sum(axis=1) * 300).astype('int64').T
    return x + 65536 << 34 | y + 32768 << 18 | z + 131072
removed = set()
kept = set()
counts = collections.Counter()
for n in d['nodes']:
    kind = n['extras']['gameClass']
    if kind == 'ground':
        continue
    for p in d['meshes'][n['mesh']]['primitives']:
        i = get(p['indices']).reshape(-1, 3)
        c = get(p['attributes']['COLOR_0'])[i][:, :, :3]
        v = get(p['attributes']['POSITION'])[i]
        mask = np.isin(c.astype(int) @ [65536, 256, 1], palette).all(1)
        ds, idx = bark.query(v[mask])
        cut = np.zeros(len(v), dtype=bool)
        if kind == 'solid':
            assert not np.ptp(ids[idx], axis=1).any() and (not ds.size or ds.max() < 0.55)
            cut[mask] = ~np.isin(ids[idx[:, 0]], keep_ids)
            counts['kept_bark'] += int((mask & ~cut).sum())
        else:
            cut[mask] = ds.max(axis=1) < 0.6
            cut |= leaf.query(v, distance_upper_bound=0.001)[0].max(1) < 0.001
        code = face_ids(v)
        removed.update(code[cut].tolist())
        kept.update(code[~cut].tolist())
        counts[kind] += int(cut.sum())
assert not removed & kept and len(removed) > 18000
cells = sorted(set((i for k, t in trees.items() if k not in keep for i in t.get('cells', []))))
assert all((world['grid']['blocked'][i] and world['grid']['heights'][i] != None for i in cells))
print(counts, len(removed), len(cells), len(saved_clusters), sum((len(t.get('cells', [])) for t in trees.values())))
data = dict(retained=sorted(keep), removed_faces=sorted(removed), unblock=cells, clusters=saved_clusters, counts=counts)
Path('assets/foliage/island_clearings.json').write_text(json.dumps(data, separators=(',', ':')) + '\n')
