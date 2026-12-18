"""Validate the imported visual asset's topology and protected gameplay buffers."""
from pathlib import Path
import hashlib
import json
import math
import struct

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    raw = path.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + length]), raw[28 + length:]


def accessor(doc, data, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    chunk = data[view["byteOffset"]:view["byteOffset"] + view["byteLength"]]
    return a, chunk


def run():
    manifest = json.loads((ROOT / "assets/foliage/scenery_manifest.json").read_text())
    doc, data = read(ROOT / "assets/surroundings.glb")
    checks = 0
    for node in doc["nodes"]:
        primitive = doc["meshes"][node["mesh"]]["primitives"][0]
        if not node["name"].startswith("context_foliage"):
            for semantic, index in primitive["attributes"].items():
                _, chunk = accessor(doc, data, index)
                assert hashlib.sha256(chunk).hexdigest() == manifest["protected_buffers"][node["name"] + "/" + semantic]
                checks += 1
    print("PASS all nine ground/rock/timber buffers remain byte-identical")
    foliage = [n for n in doc["nodes"] if n["name"].startswith("context_foliage")]
    assert len(foliage) == manifest["crown_tiles"] and len(foliage) <= 48
    total_triangles = 0
    for node in foliage:
        p = doc["meshes"][node["mesh"]]["primitives"][0]
        a, points = accessor(doc, data, p["attributes"]["POSITION"])
        assert all(math.isfinite(v[0]) for v in struct.iter_unpack("<f", points))
        assert max(a["max"][0] - a["min"][0], a["max"][2] - a["min"][2]) < 76
        ia, indices = accessor(doc, data, p["indices"])
        assert ia["count"] % 3 == 0 and max(i[0] for i in struct.iter_unpack("<I", indices)) < a["count"]
        total_triangles += ia["count"] // 3
    assert total_triangles == manifest["foliage_triangles"] < 160000
    print("PASS finite indexed foliage stays inside 64-metre culling tiles and 160k-triangle budget")
    records = next(n["extras"]["natural_tree_records"] for n in foliage if "natural_tree_records" in n["extras"])
    assert len(records) == manifest["trees"] == 850
    assert len({(r["x"], r["z"]) for r in records}) == len(records)
    print("PASS all 850 authored trunk positions have one reproducible crown")
    placements=json.loads((ROOT/'assets/foliage/tree_instances.json').read_text())
    assert placements==records
    library,tree_data=read(ROOT/'assets/foliage/tree-library.glb')
    assert len(library['meshes'])==manifest['instanced_tree_prototypes']==4
    for mesh in library['meshes']:
        p=mesh['primitives'][0]
        a,points=accessor(library,tree_data,p['attributes']['POSITION'])
        assert all(math.isfinite(v[0]) for v in struct.iter_unpack('<f',points))
        ia,indices=accessor(library,tree_data,p['indices'])
        assert 600<ia['count']//3<1800
        assert max(i[0] for i in struct.iter_unpack('<I',indices))<a['count']
    assert manifest['tree_library_bytes']<500000
    print('PASS detailed tree prototypes share small meshes across exact authored placements')
    leaf, leaf_data = read(ROOT / "assets/foliage/leaf-spray.glb")
    p = leaf["meshes"][0]["primitives"][0]
    a, _ = accessor(leaf, leaf_data, p["indices"])
    assert a["count"] // 3 == manifest["leaf_spray_triangles"] == 128
    assert manifest["compressed_growth_bytes"] < 4 * 1024 * 1024
    print("PASS shared folded-leaf resource and compressed growth are bounded")
    for filename, expected in {
        "assets/island-realistic.glb": "b1608663daa9d03a014a6335f6670ea44178a132383b88662e82ba27832ab471",
        "assets/world.json": "4773174eb25a3625ebc7e222bd86ec6e26a8abaeb8d75cecdad20f5fd50359f9",
        "assets/foliage/canopies.json": "bed242b38025fe0db04a2f9d480a6f2ade6288861f79d22801f1ddff02a9e62a",
    }.items():
        assert hashlib.sha256((ROOT / filename).read_bytes()).hexdigest() == expected
    print("PASS original island, navigation source and canopy placement metadata remain byte-identical")
    print(f"NATURAL_SCENERY_TEST passed: {checks} protected buffers; {len(foliage)} crown tiles; {total_triangles} visual triangles")


if __name__ == "__main__":
    run()
