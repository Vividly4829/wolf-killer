"""Blender-authored game foliage, preserving every collision-bearing buffer.

blender --background --python tools/blender/natural_scenery.py

Only context_foliage is replaced. Original island/source models, terrain,
rocks, bark/architecture and navigation data are never changed. The finished
crowns are tiled for frustum culling, and the original canopy transforms use
a new shared folded-leaf spray. No textures or third-party assets are added.
"""
from __future__ import annotations
from collections import defaultdict
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import random
import struct
import zlib

import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
ASSET = ROOT / "assets/surroundings.glb"
QA = ROOT / "qa/landscape"
LEAVES = ROOT / "assets/foliage/leaf-spray.glb"
TILE = 64


def read_glb(path):
    raw = path.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + length]), raw[28 + length:]


def values(doc, binary, index):
    accessor = doc["accessors"][index]
    width = {"VEC3": 3, "VEC4": 4, "SCALAR": 1}[accessor["type"]]
    assert accessor["componentType"] == 5126
    view = doc["bufferViews"][accessor["bufferView"]]
    offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride", width * 4)
    return [struct.unpack_from("<" + "f" * width, binary, offset + i * stride)
            for i in range(accessor["count"])]


def mesh_by_name(doc, name):
    node = next(n for n in doc["nodes"] if n.get("name") == name)
    return doc["meshes"][node["mesh"]]["primitives"][0]


def protected_hash(doc, binary):
    result = {}
    for name in ("context_ground", "context_rock", "context_timber"):
        primitive = mesh_by_name(doc, name)
        for semantic, index in primitive["attributes"].items():
            a = doc["accessors"][index]
            view = doc["bufferViews"][a["bufferView"]]
            data = binary[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]]
            result[name + "/" + semantic] = hashlib.sha256(data).hexdigest()
    return result


def trees_from_authored_trunks(doc, binary):
    existing = next((n.get("extras", {}).get("natural_tree_records") for n in doc["nodes"]
                     if n.get("extras", {}).get("natural_tree_records")), None)
    if existing:
        return existing
    bark = mesh_by_name(doc, "context_timber")["attributes"]
    positions = values(doc, binary, bark["POSITION"])
    colors = values(doc, binary, bark["COLOR_0"])
    adjacency = defaultdict(set)
    for i in range(0, len(positions), 3):
        if max(abs(colors[i][k] - (.20, .18, .13)[k]) for k in range(3)) > .0001:
            continue
        triangle = [tuple(round(x, 5) for x in p) for p in positions[i:i + 3]]
        for p in triangle:
            adjacency[p].update(triangle)
    unseen = set(adjacency)
    records = []
    while unseen:
        stack = [unseen.pop()]
        group = []
        while stack:
            vertex = stack.pop()
            group.append(vertex)
            for neighbor in adjacency[vertex]:
                if neighbor in unseen:
                    unseen.remove(neighbor)
                    stack.append(neighbor)
        lo = [min(v[k] for v in group) for k in range(3)]
        hi = [max(v[k] for v in group) for k in range(3)]
        if len(group) != 8 or abs(hi[0] - lo[0] - .16) > .002 or abs(hi[2] - lo[2] - .18) > .002:
            continue
        records.append({"x": (lo[0] + hi[0]) / 2, "y": lo[1], "z": (lo[2] + hi[2]) / 2,
                        "height": (hi[1] - lo[1]) / .56, "radius": .6, "color": [0., 0., 0.], "samples": 0})
    records.sort(key=lambda r: (r["x"], r["z"]))
    tree = KDTree(len(records))
    for i, record in enumerate(records): tree.insert((record["x"], 0, record["z"]), i)
    tree.balance()
    foliage = mesh_by_name(doc, "context_foliage")["attributes"]
    for p, color in zip(values(doc, binary, foliage["POSITION"]), values(doc, binary, foliage["COLOR_0"])):
        _, index, distance = tree.find((p[0], 0, p[2]))
        record = records[index]
        record["radius"] = min(3.4, max(record["radius"], distance))
        for k in range(3): record["color"][k] += color[k]
        record["samples"] += 1
    for record in records:
        record["evergreen"] = record["color"][1] / max(record["color"][2], .001) < 2.0
        record.pop("color"); record.pop("samples")
        for key in ("x", "y", "z", "height", "radius"): record[key] = round(record[key], 5)
    assert 400 <= len(records) <= 1200, len(records)
    return records


class Batch:
    def __init__(self): self.vertices, self.faces, self.colors = [], [], []
    def piece(self, vertices, faces, color):
        offset = len(self.vertices)
        self.vertices.extend(tuple(v) for v in vertices)
        self.colors.extend([color] * len(vertices))
        self.faces.extend(tuple(offset + i for i in face) for face in faces)
    def object(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces); mesh.update()
        colors = mesh.color_attributes.new(name="COLOR_0", type="FLOAT_COLOR", domain="POINT")
        for i, color in enumerate(self.colors): colors.data[i].color = color
        for polygon in mesh.polygons: polygon.use_smooth = True
        obj = bpy.data.objects.new(name, mesh); bpy.context.scene.collection.objects.link(obj)
        obj["coordinates"] = "Game metres, Y up; visual foliage only"
        return obj


def crown(batch, record, seed):
    rng = random.Random(seed)
    origin = Vector((record["x"], record["y"], record["z"]))
    radius, height = record["radius"], record["height"]
    up = Vector((0, 1, 0))
    if record["evergreen"]:
        rotation = rng.random() * math.tau
        for tier in range(5):
            center = origin + up * height * (.32 + tier * .125)
            for branch in range(4):
                angle = rotation + branch * math.tau / 4 + tier * 1.17 + rng.uniform(-.15, .15)
                direction = Vector((math.cos(angle), 0, math.sin(angle)))
                side = Vector((-direction.z, 0, direction.x))
                length = radius * (1.05 - tier * .16) * rng.uniform(.87, 1.13)
                center_offset = center + direction * .06 * radius + up * rng.uniform(-.02, .02) * height
                vertices = [center_offset,
                            center_offset + direction * length * .52 + side * length * .37,
                            center_offset + direction * length + up * height * rng.uniform(-.03, .01),
                            center_offset + direction * length * .52 - side * length * .37,
                            center_offset + direction * length * .48 + up * height * .07]
                color = (.10 + tier * .008, .19 + tier * .009, .115 + tier * .006, .78)
                gain = rng.uniform(.88, 1.11)
                batch.piece(vertices, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 3, 2), (0, 2, 1)],
                            tuple(x * gain for x in color[:3]) + (color[3],))
        tip = origin + up * height * .98
        ring = [origin + Vector((math.cos(a) * radius * .20, height * .81, math.sin(a) * radius * .20))
                for a in [0, math.tau / 3, math.tau * 2 / 3]]
        batch.piece(ring + [tip], [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)], (.14, .24, .15, .78))
    else:
        # Five offset crowns with twenty triangular facets each, smooth vertex
        # normals and an uneven windward side rather than two pointed cones.
        golden = (1 + math.sqrt(5)) / 2
        ico = [Vector(v).normalized() for v in [(-1,golden,0),(1,golden,0),(-1,-golden,0),(1,-golden,0),
                (0,-1,golden),(0,1,golden),(0,-1,-golden),(0,1,-golden),(golden,0,-1),(golden,0,1),(-golden,0,-1),(-golden,0,1)]]
        faces = [(0,11,5),(0,5,1),(0,1,7),(0,7,10),(0,10,11),(1,5,9),(5,11,4),(11,10,2),(10,7,6),(7,1,8),
                 (3,9,4),(3,4,2),(3,2,6),(3,6,8),(3,8,9),(4,9,5),(2,4,11),(6,2,10),(8,6,7),(9,8,1)]
        for lobe in range(5):
            angle = lobe * 2.39996
            center = origin + Vector((math.cos(angle) * radius * .34, height * (.58 + lobe * .062), math.sin(angle) * radius * .34))
            scale = Vector((radius * rng.uniform(.57, .76), height * rng.uniform(.13, .19), radius * rng.uniform(.57, .76)))
            vertices = [center + Vector((v.x * scale.x, v.y * scale.y, v.z * scale.z)) for v in ico]
            batch.piece(vertices, faces, (.18 + lobe * .012, .28 + lobe * .012, .095 + lobe * .006, 1.0))


def ground_cover(batch, record, ground, seed):
    rng = random.Random(seed)
    for patch in range(2):
        angle = rng.random() * math.tau
        x, z = record["x"] + math.cos(angle) * record["radius"] * .7, record["z"] + math.sin(angle) * record["radius"] * .7
        point, _, _, _ = ground.ray_cast(Vector((x, 100, z)), Vector((0, -1, 0)), 150)
        if point is None: continue
        for blade in range(3):
            angle += 2.39996
            side = Vector((math.cos(angle), 0, math.sin(angle)))
            height = rng.uniform(.12, .28)
            mid = point + Vector((0, height * .6, 0)) + side * .04
            tip = point + Vector((0, height, 0)) + side * .09
            batch.piece([point - side * .025, mid - side * .018, tip, mid + side * .018, point + side * .025],
                        [(0, 1, 3), (0, 3, 4), (1, 2, 3)], (.14, .21, .07, 1.0))


def leaf_spray():
    rng = random.Random(48931)
    batch = Batch()
    palette = [(.45,.29,.085,1),(.40,.20,.055,1),(.36,.17,.055,1),(.50,.34,.11,1),(.30,.30,.09,1)]
    for i in range(64):
        angle = i * 2.39996
        y = i / 63 * 1.7 - .85
        radius = math.sqrt(max(.05, 1 - y * y)) * rng.uniform(.58, 1.0)
        center = Vector((math.cos(angle) * radius, y, math.sin(angle) * radius))
        axis = Vector((math.cos(angle + .4), rng.uniform(-.8, .8), math.sin(angle + .4))).normalized()
        side = axis.cross(Vector((0, 1, 0))).normalized()
        normal = side.cross(axis).normalized()
        length = rng.uniform(.20, .33); width = length * .42
        vertices = [center - axis * length * .5, center - axis * length * .1 - side * width,
                    center + axis * length * .25 - side * width * .65, center + axis * length * .6,
                    center + axis * length * .25 + side * width * .65, center - axis * length * .1 + side * width,
                    center + axis * length * .07 + normal * length * .08]
        batch.piece(vertices, [(6,k,(k+1)%6) for k in range(6)], palette[i % len(palette)])
    return batch.object("BirchLeafSpray")


def add_mesh(doc, chunks, obj, material):
    mesh = obj.data
    mesh.calc_loop_triangles()
    streams = {"POSITION": [tuple(v.co) for v in mesh.vertices],
               "NORMAL": [tuple(v.normal) for v in mesh.vertices],
               "COLOR_0": [tuple(c.color) for c in mesh.color_attributes["COLOR_0"].data]}
    attributes = {}
    for semantic, data in streams.items():
        width = len(data[0]); flat = [x for v in data for x in v]
        index = len(doc["bufferViews"])
        payload = struct.pack("<" + "f" * len(flat), *flat)
        chunks.append(payload); doc["bufferViews"].append({"buffer":0,"byteLength":len(payload),"target":34962})
        accessor = {"bufferView":index,"componentType":5126,"count":len(data),"type":"VEC"+str(width)}
        if semantic == "POSITION":
            accessor["min"] = [min(v[k] for v in data) for k in range(3)]
            accessor["max"] = [max(v[k] for v in data) for k in range(3)]
        attributes[semantic] = len(doc["accessors"]); doc["accessors"].append(accessor)
    indices = [index for triangle in mesh.loop_triangles for index in triangle.vertices]
    payload = struct.pack("<" + "I" * len(indices), *indices)
    chunks.append(payload); doc["bufferViews"].append({"buffer":0,"byteLength":len(payload),"target":34963})
    index = len(doc["accessors"])
    doc["accessors"].append({"bufferView":len(chunks)-1,"componentType":5125,"count":len(indices),"type":"SCALAR"})
    doc["meshes"].append({"name":obj.name,"primitives":[{"attributes":attributes,"indices":index,"material":material,"mode":4}]})
    doc["nodes"].append({"name":obj.name,"mesh":len(doc["meshes"])-1,"extras":{"contextOnly":True,"visualFoliage":True}})
    doc["scenes"][0]["nodes"].append(len(doc["nodes"])-1)
    return len(indices) // 3


def write_glb(path, doc, chunks):
    binary = bytearray()
    for view, chunk in zip(doc["bufferViews"], chunks):
        binary.extend(b"\0" * (-len(binary) % 4)); view["byteOffset"] = len(binary)
        binary.extend(chunk)
    doc["buffers"] = [{"byteLength":len(binary)}]
    encoded = json.dumps(doc, separators=(",", ":")).encode(); encoded += b" " * (-len(encoded) % 4)
    binary.extend(b"\0" * (-len(binary) % 4))
    raw = struct.pack("<III", 0x46546c67, 2, 28 + len(encoded) + len(binary))
    raw += struct.pack("<II", len(encoded), 0x4e4f534a) + encoded
    raw += struct.pack("<II", len(binary), 0x004e4942) + binary
    path.write_bytes(raw)
    return raw


def main():
    QA.mkdir(parents=True, exist_ok=True)
    (QA / ".gdignore").touch()
    original = ASSET.read_bytes()
    baseline_asset = QA / "surroundings-before.glb"
    if not baseline_asset.exists(): baseline_asset.write_bytes(original)
    doc, binary = read_glb(ASSET)
    baseline_size = next((n.get("extras", {}).get("natural_baseline_zip_bytes") for n in doc["nodes"]
                          if n.get("extras", {}).get("natural_baseline_zip_bytes")), None)
    if baseline_size is None:
        baseline_size = len(zlib.compress(baseline_asset.read_bytes() if baseline_asset.exists() else original, 9))
    protected = protected_hash(doc, binary)
    records = trees_from_authored_trunks(doc, binary)
    ground = values(doc, binary, mesh_by_name(doc, "context_ground")["attributes"]["POSITION"])
    ground_bvh = BVHTree.FromPolygons(ground, [(i,i+1,i+2) for i in range(0,len(ground),3)], all_triangles=True)
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
    tiles = defaultdict(Batch)
    for i, record in enumerate(records):
        batch = tiles[(math.floor(record["x"] / TILE), math.floor(record["z"] / TILE))]
        crown(batch, record, 28491 + i * 19)
        ground_cover(batch, record, ground_bvh, 17031 + i * 37)
    objects = [batch.object("context_foliage_%d_%d" % key) for key, batch in sorted(tiles.items())]
    # Keep the three protected original meshes/accessors verbatim and repack
    # only their original buffer views. Foliage has no gameplay collision.
    output = deepcopy(doc)
    keep = [n for n in output["nodes"] if not n.get("name", "").startswith("context_foliage")]
    output["nodes"] = keep; output["meshes"] = output["meshes"][:3]
    output["accessors"] = output["accessors"][:9]; output["bufferViews"] = output["bufferViews"][:9]
    output["scenes"] = [{"nodes":list(range(len(keep)))}]
    chunks = [binary[v.get("byteOffset",0):v.get("byteOffset",0)+v["byteLength"]] for v in output["bufferViews"]]
    foliage_triangles = sum(add_mesh(output, chunks, obj, 3) for obj in objects)
    output["nodes"][3]["extras"]["natural_tree_records"] = records
    output["nodes"][3]["extras"]["natural_baseline_zip_bytes"] = baseline_size
    assert foliage_triangles < 160000, foliage_triangles
    raw = write_glb(ASSET, output, chunks)
    verified, data = read_glb(ASSET)
    assert protected_hash(verified, data) == protected, "Collision geometry changed"
    spray = leaf_spray()
    leaf_doc = {"asset":{"version":"2.0","generator":"Wolf Island Blender folded birch leaves"},"scene":0,"scenes":[{"nodes":[]}],
                "nodes":[],"meshes":[],"accessors":[],"bufferViews":[],"materials":[{"name":"AutumnLeaves","doubleSided":True}]}
    leaf_chunks = []
    spray_triangles = add_mesh(leaf_doc, leaf_chunks, spray, 0)
    leaf_raw = write_glb(LEAVES, leaf_doc, leaf_chunks)
    additional_compressed = len(zlib.compress(raw,9)) + len(zlib.compress(leaf_raw,9)) - baseline_size
    assert additional_compressed < 4 * 1024 * 1024, additional_compressed
    report = {"trees":len(records),"crown_tiles":len(objects),"foliage_triangles":foliage_triangles,"leaf_spray_triangles":spray_triangles,
              "protected_buffers":protected,"surroundings_bytes":len(raw),"leaf_spray_bytes":len(leaf_raw),
              "compressed_growth_bytes":additional_compressed,"source_island_unchanged":True}
    (ROOT / "assets/foliage/scenery_manifest.json").write_text(json.dumps(report,indent=2))
    (QA / "build-report.json").write_text(json.dumps(report,indent=2))
    bpy.ops.wm.save_as_mainfile(filepath=str(QA / "natural-scenery.blend"))
    print("NATURAL_SCENERY", json.dumps(report), flush=True)


if __name__ == "__main__":
    main()
