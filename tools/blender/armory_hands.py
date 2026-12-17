"""Refine the existing gripping hand with field-coat sleeves and stitched cuffs.
The source hand and its exact grip coordinates remain intact; visual art only.
"""
from pathlib import Path
import bpy, math, sys
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/models/armory'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'assets/adult_hand.glb'))

def xyz(p):return Vector((p[0],-p[2],p[1]))
def material(name,color,roughness):
    mat=bpy.data.materials.new('armory_'+name);mat.diffuse_color=(*color,1);mat.use_nodes=True
    node=mat.node_tree.nodes.get('Principled BSDF');node.inputs['Base Color'].default_value=(*color,1);node.inputs['Roughness'].default_value=roughness
    return mat
skin=material('skin',(.43,.265,.18),.68)
wool=material('cloth',(.105,.125,.087),.85)
leather=material('leather',(.068,.062,.043),.75)
thread=material('cloth',(.22,.22,.16),.82)
for obj in bpy.context.scene.objects:
    if obj.type!='MESH':continue
    obj.data.materials.clear();obj.data.materials.append(skin)
    uv=obj.data.uv_layers.new(name='SkinGrain')
    for poly in obj.data.polygons:
        axis=max(range(3),key=lambda k:abs(poly.normal[k]))
        a,b=((1,2) if axis==0 else (0,2) if axis==1 else (0,1))
        for li in poly.loop_indices:
            p=obj.data.vertices[obj.data.loops[li].vertex_index].co
            uv.data[li].uv=(p[a]*9,p[b]*9)

def tube(name,a,b,rows,mat,folds=0):
    a=xyz(a);b=xyz(b);axis=(b-a).normalized();right=axis.cross(Vector((1,0,0))).normalized();up=axis.cross(right).normalized()
    vertices=[];faces=[];uvs=[];segments=28
    for j,(t,radius) in enumerate(rows):
        for k in range(segments):
            angle=k*math.tau/segments
            ripple=1+folds*(math.sin(angle*7+t*19)+.4*math.sin(angle*11-t*10))
            p=a.lerp(b,t)+(right*math.cos(angle)+up*math.sin(angle))*radius*ripple
            vertices.append(p);uvs.append((k/segments,t*2))
    for j in range(len(rows)-1):
        for k in range(segments):
            n=(k+1)%segments;faces.append((j*segments+k,j*segments+n,(j+1)*segments+n,(j+1)*segments+k))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(vertices,[],faces);mesh.update();mesh.materials.append(mat)
    uv=mesh.uv_layers.new(name='TailoredWeave')
    for poly in mesh.polygons:
        poly.use_smooth=True
        for li in poly.loop_indices:uv.data[li].uv=uvs[mesh.loops[li].vertex_index]
    obj=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(obj)
    return obj,a,b,right,up

obj,a,b,right,up=tube('Waxed field-coat sleeve',(.035,-.093,.129),(.085,-.285,.34),
    [(0,.034),(.08,.036),(.13,.043),(.19,.040),(.26,.046),(.34,.044),(.40,.049),(.49,.047),(.58,.051),(.70,.052),(.83,.057),(1,.062)],wool,.035)
tube('Bound leather cuff',(.030,-.075,.104),(.041,-.116,.154),[(0,.034),(.10,.037),(.22,.037),(.80,.039),(.93,.038),(1,.035)],leather,.008)
# Twin fine stitched seams sit on the cuff and sleeve edge, not on the fingers.
def stitch(p,q,r=.00065):
    direction=q-p;mid=(p+q)*.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=5,radius=r,depth=direction.length,location=mid)
    ob=bpy.context.object;ob.rotation_euler=direction.to_track_quat('Z','Y').to_euler();ob.data.materials.append(thread);ob.name='Cuff stitching'
ca=xyz((.030,-.075,.104));cb=xyz((.041,-.116,.154));axis=(cb-ca).normalized();right=axis.cross(Vector((1,0,0))).normalized();up=axis.cross(right).normalized()
for t in (.17,.82):
    center=ca.lerp(cb,t);r=.0375 if t<.5 else .0395
    for k in range(24):
        angle=math.tau*k/24
        p=center+(right*math.cos(angle)+up*math.sin(angle))*r
        q=center+(right*math.cos(angle+.12)+up*math.sin(angle+.12))*r
        stitch(p,q)
# Join each finish into a single mesh; hands do not animate their fingers.
for mat in (skin,wool,leather,thread):
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and len(o.data.materials) and o.data.materials[0]==mat]
    bpy.ops.object.select_all(action='DESELECT')
    for ob in meshes:ob.select_set(True)
    if meshes:bpy.context.view_layer.objects.active=meshes[0];bpy.ops.object.join()
bpy.ops.export_scene.gltf(filepath=str(OUT/'field_hand.glb'),export_format='GLB',export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
print('FIELD_HAND_EXPORTED',sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type=='MESH'))
