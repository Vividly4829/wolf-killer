"""Export the approved lighthouse-house model into game coordinates.

Run with Blender's Python module 5.2+ and shapely installed:
    python tools/export_tower_house.py /path/to/approved.blend

Only visible house/terrace geometry is exported. No documents, source paths,
architectural labels, hidden alternatives, or other private data are copied.
The original .blend is read-only. The original island GLB remains untouched.
"""
from pathlib import Path
import argparse
import hashlib
import json
import math
import struct
import collections
import re

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from shapely.geometry import Polygon, Point
from shapely.ops import unary_union


ROOT = Path(__file__).resolve().parents[1]
# Cabin-local rectangle whose old architectural geometry is replaced.
REPLACE = (-6.15, 9.40, -10.45, 7.15)
PORTALS = [
    {"center": [-.484, 4.95, 4.207], "yaw": .2, "extent": [1.05, 1.02, .60]},
    {"center": [-3.5, 4.95, -.64], "yaw": .2, "extent": [.65, 1.02, .55]},
    {"center": [-10.11, 4.95, 4.68], "yaw": .2 + math.pi / 2, "extent": [.60, 1.02, .50]},
    {"center": [-6.85, 4.95, 13.47], "yaw": .2, "extent": [.60, 1.02, .50]},
    {"center": [-8.82, 4.95, 12.17], "yaw": .2 + math.pi / 2, "extent": [.60, 1.02, .50]},
    {"center": [-7.54, 4.95, 10.08], "yaw": .2, "extent": [.60, 1.02, .55]},
    {"center": [-3.5, 4.95, 3.73], "yaw": .2, "extent": [.60, 1.02, .50]},
    {"center": [-7.12, 4.95, 2.76], "yaw": 1.7715, "extent": [.55, 1.02, .60], "name": "Retained house to west wing"},
]
UPPER_PORTAL = {"center": [-6.10955, 8.34, 11.61721], "yaw": 1.7715,
                "extent": [.50, 1.03, .30], "floor_height": 7.30,
                "name": "Upper lantern entrance"}


def gameplay_omission(obj):
    """Remove gameplay obstructions without touching the architectural source."""
    name=obj.name.lower()
    cols=[c.name for c in obj.users_collection]
    if any(c.startswith(('R19 | 10','R17 | 30')) for c in cols):return 'railings'
    rails=('railing','balustrade','baluster','fence','handrail','low white rail',
           'white tower terrace guard','terrace perimeter post','east ladder gate',
           'top rail below roof','privacy screen')
    if any(term in name for term in rails):return 'railings'
    if any(c.startswith(('26 Interior','PROPOSAL 11 | 40')) for c in cols):return 'furniture'
    if any(c.startswith('25 Interior') for c in cols):
        if not name.startswith(('living | brick','living | corner chimney','living | flue','living | stove','kitchen | floor access hatch','kitchen | hatch jamb')):
            return 'furniture'
    leaf_parts=('door leaf','entrance leaf','entrance door','entrance brass',
                'ocean stair door lower panel','west door lower panel','ocean door brass','door handle')
    if any(term in name for term in leaf_parts):return 'doors'
    if re.search(r'east slider \d+ (clear pane|rail|stile|horizontal|vertical|recessed)',name):return 'doors'
    if 'sliding door flush track' in name or 'sliding door recessed pull' in name:return 'doors'
    return None


def inside_portal(point):
    x, y, z = point[0], point[2], -point[1]
    for p in PORTALS:
        dx, dy, dz = x-p["center"][0], y-p["center"][1], z-p["center"][2]
        c, s = math.cos(p["yaw"]), math.sin(p["yaw"])
        qx, qz = c*dx-s*dz, s*dx+c*dz
        if abs(qx)<p["extent"][0] and abs(dy)<p["extent"][1] and abs(qz)<p["extent"][2]:
            return True
    return False


def material_color(material):
    color = [0.7, 0.7, 0.7, 1.0]
    if material:
        color = list(material.diffuse_color)
        if material.use_nodes:
            node = next((n for n in material.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
            if node:
                color = list(node.inputs['Base Color'].default_value)
                color[3] = float(node.inputs['Alpha'].default_value)
        if any(word in material.name.lower() for word in ('glass','glazing')):
            color = [.63, .79, .85, .22]
        if material.name.startswith('Cabin red |'):
            # Match the remodel's white weatherboards across the retained wing.
            color = [.78, .77, .71, 1.0]
    return color


def write_glb(path, groups):
    doc = dict(asset={"version":"2.0","generator":"Wolf Island approved house exporter"},
               scene=0, scenes=[{"nodes":[]}], nodes=[], meshes=[], materials=[],
               buffers=[{"byteLength":0}], bufferViews=[], accessors=[])
    binary = bytearray()

    def accessor(values, kind, component=5126):
        data = np.asarray(values, dtype='<f4' if component == 5126 else '<u4')
        binary.extend(b'\0'*(-len(binary)%4))
        view = len(doc['bufferViews'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(binary),byteLength=data.nbytes))
        binary.extend(data.tobytes())
        item = dict(bufferView=view,componentType=component,count=len(data),type=kind)
        if kind == 'VEC3':
            item.update(min=data.min(axis=0).tolist(),max=data.max(axis=0).tolist())
        doc['accessors'].append(item)
        return len(doc['accessors'])-1

    for name, parts in groups.items():
        if not parts: continue
        vertices, normals, colors = [np.concatenate([p[i] for p in parts]) for i in range(3)]
        pos = accessor(vertices,'VEC3'); normal = accessor(normals,'VEC3'); color = accessor(colors,'VEC4')
        material = {"name":name,"doubleSided":True,"pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"metallicFactor":0,"roughnessFactor":.78}}
        if name == 'glass':
            material['alphaMode']='BLEND'; material['pbrMetallicRoughness']['roughnessFactor']=.12
        doc['materials'].append(material)
        doc['meshes'].append({"primitives":[{"attributes":{"POSITION":pos,"NORMAL":normal,"COLOR_0":color},"material":len(doc['materials'])-1}]})
        doc['nodes'].append({"name":"TowerHouse_"+name,"mesh":len(doc['meshes'])-1})
        doc['scenes'][0]['nodes'].append(len(doc['nodes'])-1)
    binary.extend(b'\0'*(-len(binary)%4));doc['buffers'][0]['byteLength']=len(binary)
    encoded=json.dumps(doc,separators=(',',':')).encode();encoded+=b' '*(-len(encoded)%4)
    path.write_bytes(struct.pack('<III',0x46546C67,2,28+len(encoded)+len(binary))+struct.pack('<II',len(encoded),0x4E4F534A)+encoded+struct.pack('<II',len(binary),0x004E4942)+binary)


def cut_doorways(parts):
    """Bake open gameplay doorways without changing the architectural source."""
    values=np.concatenate(parts,axis=1).reshape(-1,3,10)
    for portal in PORTALS+[UPPER_PORTAL]:
        yaw=portal['yaw'];c,s=math.cos(yaw),math.sin(yaw)
        rotation=np.array([[c,0,-s],[0,1,0],[s,0,c]],dtype=np.float32)
        local=(values[:,:,:3]-np.array(portal['center']))@rotation.T
        extent=np.array(portal['extent'])
        candidates=np.all(local.min(axis=1)<extent,axis=1)&np.all(local.max(axis=1)>-extent,axis=1)
        chunks=[values[~candidates]]
        for face,q in zip(values[candidates],local[candidates]):
            remaining=np.concatenate((face,q),axis=1)
            for axis in range(3):
                for sign in (-1,1):
                    def clip(poly,inside):
                        out=[]
                        for i,a in enumerate(poly):
                            b=poly[(i+1)%len(poly)];da=a[10+axis]*sign-extent[axis];db=b[10+axis]*sign-extent[axis]
                            ka=da<=0 if inside else da>0;kb=db<=0 if inside else db>0
                            if ka:out.append(a)
                            if ka!=kb:out.append(a+(b-a)*(da/(da-db)))
                        return np.asarray(out)
                    outside=clip(remaining,False)
                    for k in range(1,len(outside)-1):chunks.append(np.array([[outside[0,:10],outside[k,:10],outside[k+1,:10]]]))
                    remaining=clip(remaining,True)
                    if len(remaining)==0:break
                if len(remaining)==0:break
        values=np.concatenate(chunks)
    flat=values.reshape(-1,10)
    return flat[:,:3],flat[:,3:6],flat[:,6:]


def main():
    parser=argparse.ArgumentParser();parser.add_argument('model',type=Path);args=parser.parse_args()
    source_hash=hashlib.sha256(args.model.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(args.model))
    cabin=next(o for o in bpy.data.objects if o.name.startswith('CABIN | local plan axes'))
    inverse=cabin.matrix_world.inverted();deps=bpy.context.evaluated_depsgraph_get()
    groups=collections.defaultdict(list);collision_vertices=[];collision_faces=[];floor_vertices=[];floor_faces=[]
    selected=0;omitted=collections.Counter();terrace_polygons=[]
    for obj in bpy.data.objects:
        if obj.type!='MESH' or obj.hide_render:continue
        ancestor=obj.parent
        while ancestor and ancestor!=cabin:ancestor=ancestor.parent
        architecture=ancestor==cabin and not any(c.name.startswith(('90 ','R22 | 40')) for c in obj.users_collection)
        birch=obj.name.startswith(('Existing birch |','Tree opening |'))
        ground=any(c.name.startswith('02 Site | mapped shoreline') for c in obj.users_collection)
        if not (architecture or birch or ground):continue
        omission=gameplay_omission(obj)
        if omission:
            omitted[omission]+=1
            continue
        evaluated=obj.evaluated_get(deps);mesh=evaluated.to_mesh();mesh.calc_loop_triangles()
        points=np.empty((len(mesh.vertices),3),dtype=np.float32);mesh.vertices.foreach_get('co',points.ravel())
        mat=np.asarray(obj.matrix_world,dtype=np.float32)
        points=points@mat[:3,:3].T+mat[:3,3]
        tris=np.empty((len(mesh.loop_triangles),3),dtype=np.int32);mesh.loop_triangles.foreach_get('vertices',tris.ravel())
        coords=points[tris]
        materials=np.empty(len(tris),dtype=np.int32);mesh.loop_triangles.foreach_get('material_index',materials)
        colors=np.asarray([material_color(m) for m in mesh.materials] or [[.7,.7,.7,1]],dtype=np.float32)
        face_colors=colors[np.minimum(materials,len(colors)-1)]
        leaves=any(w in obj.name.lower() for w in ('leaves','flower','foliage','petal'))
        if not ground:
            selected+=1
            for glass in (False,True):
                mask=(face_colors[:,3]<.9)==glass
                if not np.any(mask):continue
                c=coords[mask];n=np.cross(c[:,1]-c[:,0],c[:,2]-c[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10)
                # Blender Z-up -> Godot/glTF Y-up, with world placement baked in.
                p=c.reshape(-1,3)[:,[0,2,1]];p[:,2]*=-1
                normal=np.repeat(n,3,axis=0)[:,[0,2,1]];normal[:,2]*=-1
                color=np.repeat(face_colors[mask],3,axis=0)
                groups['glass' if glass else ('foliage' if leaves else 'solid')].append((p,normal,color))
        if not leaves and not birch:
            start=len(collision_vertices);collision_vertices.extend(points.tolist());collision_faces.extend((tris+start).tolist())
        label=obj.name.lower()
        walkable=any(w in label for w in ('floor','terrace','deck','step','stair','landing','approach','threshold'))
        walkable=walkable and not any(w in label for w in ('cornice','ladder','door lower','door light','rail','rafter','support','post'))
        if ground or walkable:
            start=len(floor_vertices);floor_vertices.extend(points.tolist());floor_faces.extend((tris+start).tolist())
            if not ground:
                normals=np.cross(coords[:,1]-coords[:,0],coords[:,2]-coords[:,0])
                for face,normal in zip(coords,normals):
                    if normal[2]>.00001 and 3.40<float(face[:,2].mean())<4.12:
                        polygon=Polygon([(float(p[0]),float(-p[1])) for p in face])
                        if polygon.area>.00001:terrace_polygons.append(polygon)
        evaluated.to_mesh_clear()
    print('Selected house objects',selected,flush=True)
    def upper_outline(apothem):
        radius=apothem/math.cos(math.pi/8)
        points=[cabin.matrix_world@Vector((-1.81+radius*math.cos(math.pi/8+i*math.pi/4),-7.03+radius*math.sin(math.pi/8+i*math.pi/4),0)) for i in range(8)]
        return [[round(p.x,5),round(-p.y,5)] for p in points]
    # The authored shoulder is only ~0.65m wide. A 0.35m game-only extension
    # provides a complete upper walking circuit, without restoring railings.
    inner_ring=upper_outline(1.80);outer_ring=upper_outline(2.15)
    triangles=[];ring_colors=[]
    for i in range(8):
        j=(i+1)%8
        a,b,c,d=[np.array([p[0],7.285,p[1]]) for p in (inner_ring[i],outer_ring[i],outer_ring[j],inner_ring[j])]
        triangles.extend([[a,b,c],[a,c,d]])
        ring_colors.extend([[.12,.14,.14,1]]*2)
        lower_b=b-np.array([0,.12,0]);lower_c=c-np.array([0,.12,0])
        triangles.extend([[b,lower_b,lower_c],[b,lower_c,c]])
        ring_colors.extend([[.78,.77,.71,1]]*2)
    coords=np.asarray(triangles,dtype=np.float32)
    normals=np.cross(coords[:,1]-coords[:,0],coords[:,2]-coords[:,0]);normals/=np.linalg.norm(normals,axis=1)[:,None]
    groups['solid'].append((coords.reshape(-1,3),np.repeat(normals,3,axis=0),np.repeat(np.asarray(ring_colors,dtype=np.float32),3,axis=0)))
    for name,parts in groups.items():
        combined=tuple(np.concatenate([p[i] for p in parts]) for i in range(3))
        groups[name]=[cut_doorways(combined)]
    asset=ROOT/'assets/tower-house.glb';write_glb(asset,groups)
    collision=BVHTree.FromPolygons(collision_vertices,collision_faces,all_triangles=True)
    floors=BVHTree.FromPolygons(floor_vertices,floor_faces,all_triangles=True)
    data=json.loads((ROOT/'assets/world.json').read_text());grid=data['grid'];patch=[]
    old=next(b for b in data['buildings'] if b['name']=='Cabin')
    old_polygon=Polygon([(p[0],p[2]) for p in old['outline']])
    # Re-sample only the replaced architectural area at the ground-floor level.
    for index,old_height in enumerate(grid['heights']):
        x=grid['origin'][0]+index%grid['width']*grid['cellSize'];z=grid['origin'][1]+index//grid['width']*grid['cellSize']
        local=inverse@Vector((x,-z,3.85))
        if not (REPLACE[0]<local.x<REPLACE[1] and REPLACE[2]<local.y<REPLACE[3]):continue
        # Rebuild the retained rooms too: removed bunks, tables and cabinets must
        # release their old navigation cells as well as their visible geometry.
        p,n,_,_=floors.ray_cast(Vector((x,-z,4.45)),Vector((0,0,-1)),10)
        if p is None:continue
        height=float(p.z);blocked=0
        # A full standing player must fit; use head/torso/ankle clearance and radius.
        for h in (.25,.95,1.73):
            if blocked:break
            origin=Vector((x,-z,height+h))
            for dx,dy in ((1,0),(-1,0),(0,1),(0,-1),(.707,.707),(-.707,.707),(.707,-.707),(-.707,-.707)):
                hit,_,_,_=collision.ray_cast(origin,Vector((dx,dy,0)),.18)
                if hit is not None and not inside_portal(hit):blocked=1;break
        # Reject shelves/low overhead obstructions without rejecting tall roofs.
        hit,_,_,_=collision.ray_cast(Vector((x,-z,height+.10)),Vector((0,0,1)),1.78)
        if hit is not None and not inside_portal(hit):blocked=1
        patch.append([index,round(height,4),blocked])
    def world_polygon(points):
        q=[cabin.matrix_world@Vector((x,y,0)) for x,y in points]
        return Polygon([(v.x,-v.y) for v in q])
    # Ground-floor plan: retained house + 3m wing + octagonal lower tower.
    wing=world_polygon([(-3.31,-6.6),(0.12,-6.6),(0.12,5.97),(-3.31,5.97)])
    radius=1.79/math.cos(math.pi/8)
    tower=world_polygon([(-1.81+radius*math.cos(math.pi/8+i*math.pi/4),-7.03+radius*math.sin(math.pi/8+i*math.pi/4)) for i in range(8)])
    plan=unary_union([old_polygon,wing,tower])
    assert plan.geom_type=='Polygon'
    avoidance=unary_union([plan]+terrace_polygons).buffer(.08).buffer(-.08).simplify(.06,preserve_topology=True)
    pieces=list(avoidance.geoms) if avoidance.geom_type=='MultiPolygon' else [avoidance]
    avoidance=max(pieces,key=lambda p:p.intersection(plan).area)
    room_targets=[{"name":r['name'],"point":r['navigationPoint']} for r in data['rooms'][:6]]
    room_targets.extend([{"name":"West wing north","point":[-9.25,3.85,-.75]}, {"name":"West wing middle","point":[-8.75,3.85,2.75]}, {"name":"West wing south","point":[-8.5,3.85,7.5]}, {"name":"Tower armory","point":[-7.25,3.85,11.75]}])
    upper_floor={"height":7.30,"ceiling_height":9.40,"center":[-7.18747,7.30,11.83651],"outline":outer_ring,"interior_outline":upper_outline(1.10),"entrance":UPPER_PORTAL}
    ladder={"bottom":[-4.286,3.75,11.2462],"top":[-4.9045,7.30,11.3722],"bottom_exit":[-3.992,3.75,11.1864],"top_exit":[-5.55099,7.30,11.50357],"facing_yaw":1.7715}
    metadata={"version":3,"source_sha256":source_hash,"design":"White timber lighthouse adapted for gameplay: connected house rooms, open terrace, tower armory and accessible upper lantern with a full balcony circuit", "objects_exported":selected,"objects_omitted_for_gameplay":dict(omitted),"triangles":sum(len(p[0])//3 for g in groups.values() for p in g),"cabin_transform":[list(row) for row in cabin.matrix_world],"replace_local_bounds":REPLACE,"portals":PORTALS,"floor_height":3.85,"outline":[[round(x,5),3.85,round(z,5)] for x,z in list(plan.exterior.coords)[:-1]],"mob_exclusion_outline":[[round(x,5),round(z,5)] for x,z in list(avoidance.exterior.coords)[:-1]],"navigation_patch":patch,"room_targets":room_targets,"upper_floor":upper_floor,"ladder":ladder}
    (ROOT/'assets/tower-house.json').write_text(json.dumps(metadata,separators=(',',':')))
    assert hashlib.sha256(args.model.read_bytes()).hexdigest()==source_hash
    print('Exported',asset.stat().st_size,'bytes;',metadata['triangles'],'triangles;',len(patch),'navigation cells',flush=True)
    print('Omitted for gameplay',dict(omitted),'mob exclusion bounds',avoidance.bounds,flush=True)


if __name__=='__main__':main()
