"""Live cabin supply-table and coffee art, in the original gameplay coordinates.
No collision, item locations or interaction data are exported.
"""
from pathlib import Path
import bpy, math
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2];OUT=ROOT/'assets/models/props';OUT.mkdir(parents=True,exist_ok=True)
def xyz(p):return (p[0],-p[2],p[1])
def mat(name,color,rough=.6,metal=0):
    material=bpy.data.materials.new(name);material.use_nodes=True
    node=material.node_tree.nodes.get('Principled BSDF');node.inputs['Base Color'].default_value=(*color,1);node.inputs['Roughness'].default_value=rough;node.inputs['Metallic'].default_value=metal
    return material
def cube(name,p,size,material,bevel=.005):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(p));o=bpy.context.object;o.name=name;o.dimensions=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(material)
    if bevel:
        mod=o.modifiers.new('Worn eased corners','BEVEL');mod.width=bevel;mod.segments=2;bpy.ops.object.modifier_apply(modifier=mod.name)
        normal=o.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL');normal.keep_sharp=True;bpy.ops.object.modifier_apply(modifier=normal.name)
    uv=o.data.uv_layers.active or o.data.uv_layers.new(name='WoodGrain')
    for face in o.data.polygons:
        axis=max(range(3),key=lambda k:abs(face.normal[k]))
        for li in face.loop_indices:
            q=o.data.vertices[o.data.loops[li].vertex_index].co
            uv.data[li].uv=(q.x*1.2,(q.y if axis==2 else q.z)*4)
    return o
def lathe(name,profile,material,segments=64):
    verts=[];faces=[]
    for radius,y in profile:
        for k in range(segments):
            a=k*math.tau/segments;verts.append(xyz((radius*math.cos(a),y,radius*math.sin(a))))
    for j in range(len(profile)-1):
        for k in range(segments):
            n=(k+1)%segments;faces.append((j*segments+k,j*segments+n,(j+1)*segments+n,(j+1)*segments+k))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.materials.append(material)
    for p in mesh.polygons:p.use_smooth=True
    obj=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(obj);return obj
def save(name):
    # Merge only meshes with the same finish; preserve the local game origin.
    for material in list(bpy.data.materials):
        items=[o for o in bpy.context.scene.objects if o.type=='MESH' and len(o.data.materials) and o.data.materials[0]==material]
        if not items:continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in items:o.select_set(True)
        bpy.context.view_layer.objects.active=items[0];bpy.ops.object.join()
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
    print('CABIN_PROP',name,sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type=='MESH'))

bpy.ops.wm.read_factory_settings(use_empty=True)
wood=mat('armory_wood',(.16,.085,.038),.6);iron=mat('Blackened furniture iron',(.052,.060,.063),.65,.65)
canvas=mat('Folded supply cloth',(.23,.255,.21),.88)
for k in range(5):cube('Individual seasoned table plank',(0,0,(k-2)*.12),(1,.11,.117),wood,.007)
for x in (-.415,.415):
    for z in (-.215,.215):cube('Tapered workbench leg',(x,-.20,z),(.075,.30,.075),wood,.008)
for z in (-.22,.22):cube('Mortised table apron',(0,-.10,z),(.90,.10,.045),wood,.004)
for x in (-.415,.415):cube('Lower stretcher',(x,-.25,0),(.055,.045,.46),wood,.004)
cube('Long cross brace',(0,-.25,0),(.86,.04,.045),wood,.004)
for x in (-.42,.42):
    for z in (-.23,.23):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=5,radius=1,location=xyz((x,.057,z)));n=bpy.context.object;n.name='Recessed iron fastener';n.scale=(.006,.006,.0015);n.data.materials.append(iron)
# Small folded cloth under a pickup; its thin edge does not bury the item.
for layer in range(3):cube('Folded field cloth',(-.30,.058+layer*.002,.075),(.26,.002,.28),canvas,.001)
save('supply_table')

bpy.ops.wm.read_factory_settings(use_empty=True)
enamel=mat('Deep blue enamel',(.025,.075,.11),.24,.12);cream=mat('Warm ivory glaze',(.70,.65,.49),.21)
rim=mat('Worn rolled steel rim',(.15,.17,.18),.3,.75);coffee=mat('Fresh black coffee',(.042,.018,.006),.18)
lathe('Hollow enamel cup',[(.043,-.049),(.046,-.045),(.052,-.027),(.059,.027),(.064,.049),(.065,.055),(.061,.056),(.059,.048),(.055,.022),(.049,-.025),(.042,-.042),(0,-.042)],enamel)
lathe('Ivory cup interior',[(.061,.049),(.057,.025),(.051,-.024),(.044,-.039),(0,-.039)],cream)
lathe('Rolled drinking rim',[(.061,.050),(.064,.051),(.065,.054),(.064,.057),(.061,.058),(.059,.055),(.060,.052),(.061,.050)],rim)
lathe('Enamel saucer',[(0,-.060),(.058,-.060),(.080,-.058),(.099,-.050),(.102,-.045),(.099,-.042),(.082,-.049),(.060,-.053),(0,-.053)],enamel)
lathe('Coffee meniscus',[(0,.043),(.055,.043),(.058,.045),(.059,.047)],coffee)
bpy.ops.mesh.primitive_torus_add(major_segments=40,minor_segments=10,location=xyz((.072,0,0)),major_radius=.029,minor_radius=.006,rotation=(math.pi/2,0,0));handle=bpy.context.object;handle.name='Rounded enamel handle';handle.data.materials.append(enamel)
lathe('Saucer fine cream band',[(.090,-.0465),(.095,-.0445)],cream)
save('coffee_set')
