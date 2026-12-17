"""Blender finishing pass for the complete game armory (visuals only).

First run Godot tools/blender/export_armory_source.gd. This script consumes
that isolated interchange, retaining each mesh's local coordinates and ID.
It never alters action pivots, muzzles, gameplay data or authored source art.
Textures are shared external resources, avoiding 38 embedded copies.
"""
from pathlib import Path
import bpy, bmesh, math, json, sys, struct
import numpy as np
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'qa/armory-art/source'
OUT=ROOT/'assets/models/armory'
OUT.mkdir(parents=True,exist_ok=True)
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
SELECT=[] if '--textures-only' in args else [int(x) for x in args] if args else list(range(38))

def image(name, values, linear=False):
    n=values.shape[0]
    pixels=np.ones((n,n,4),dtype=np.float32)
    pixels[:,:,:3]=values[:,:,None] if values.ndim==2 else values
    im=bpy.data.images.new(name,width=n,height=n,alpha=False,float_buffer=False)
    im.colorspace_settings.name='Non-Color' if linear else 'sRGB'
    im.pixels.foreach_set(pixels.ravel())
    im.filepath_raw=str(OUT/(name+'.png'));im.file_format='PNG';im.save()
    bpy.data.images.remove(im)

def textures():
    n=256;y,x=np.mgrid[0:n,0:n]/n;tau=math.tau
    rng=np.random.default_rng(961877)
    noise=rng.random((n,n))-.5
    warp=.075*np.sin(tau*x)+.032*np.sin(tau*x*3)+.014*np.sin(tau*(x*7+y*2))
    grain=np.sin(tau*(y*12+warp*7))*.5+.5
    fine=np.sin(tau*(y*71+warp*31))*.5+.5
    pores=np.maximum(0,np.sin(tau*(y*83+warp*55))-.72)**3
    wood=.84+.055*grain+.025*fine-.12*pores+noise*.014
    scratches=(np.maximum(0,np.sin(tau*(y*211+x*.03))-.97)*5)
    metal=.91+noise*.045-scratches*.35+.025*np.sin(tau*y*11)
    leather=.78+noise*.08+.045*np.sin(tau*x*63)*np.sin(tau*y*59)
    weave=(np.sin(tau*x*128)*np.sin(tau*y*128))
    cloth=.79+.035*weave+noise*.025+.02*np.sin(tau*y*9)
    skin=.86+noise*.025+.015*np.sin(tau*x*31)*np.cos(tau*y*37)
    for name,albedo,strength,rough in [('wood',wood,.5,.52),('metal',metal,.48,.40),('leather',leather,1.1,.72),('cloth',cloth,.5,.86),('skin',skin,.3,.62)]:
        image(name+'_albedo',np.clip(albedo,0,1))
        dx=(np.roll(albedo,-1,axis=1)-np.roll(albedo,1,axis=1))*strength
        dy=(np.roll(albedo,-1,axis=0)-np.roll(albedo,1,axis=0))*strength
        normal=np.dstack((-dx,-dy,np.ones_like(dx)));normal/=np.linalg.norm(normal,axis=2)[:,:,None]
        image(name+'_normal',normal*.5+.5,True)
        image(name+'_roughness',np.clip(rough+(1-albedo)*.22+noise*.035,.1,.98),True)

def finish_mesh(obj):
    mesh=obj.data
    role=mesh.materials[0].name.split('armory_',1)[-1].split('.')[0] if mesh.materials else 'other'
    metal=role in ['steel','edge','black','brass','silver','copper','gold','metal']
    wood=role=='wood'
    # Weld only numerical duplicates, then chamfer sharp manufactured edges.
    # Broad silhouette and every moving part's pivot remain unchanged.
    bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000001);bm.to_mesh(mesh);bm.free()
    bpy.context.view_layer.objects.active=obj;obj.select_set(True)
    if metal or wood or role in ['ivory','horn','fuel']:
        bevel=obj.modifiers.new('Soft machined edge highlights','BEVEL')
        bevel.width=.00065 if metal else .0012
        bevel.segments=2;bevel.limit_method='WEIGHT'
        bm=bmesh.new();bm.from_mesh(mesh);weights=bm.edges.layers.float.get('bevel_weight_edge') or bm.edges.layers.float.new('bevel_weight_edge')
        for edge in bm.edges: edge[weights]=1.0 if edge.is_manifold and edge.calc_length()>.012 and edge.calc_face_angle()>.66 else 0.0
        bm.to_mesh(mesh);bm.free()
        bevel.use_clamp_overlap=True;bevel.harden_normals=True
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    mesh=obj.data
    for poly in mesh.polygons: poly.use_smooth=True
    bm=bmesh.new();bm.from_mesh(mesh)
    for edge in bm.edges:
        if edge.is_manifold: edge.smooth=edge.calc_face_angle()<.70
    bm.to_mesh(mesh);bm.free()
    normal=obj.modifiers.new('Weighted surface normals','WEIGHTED_NORMAL');normal.keep_sharp=True;normal.weight=35
    bpy.ops.object.modifier_apply(modifier=normal.name)
    mesh=obj.data
    uv=mesh.uv_layers.get('FinishingUV') or mesh.uv_layers.new(name='FinishingUV')
    colors=mesh.color_attributes.get('COLOR_0') or mesh.color_attributes.new(name='COLOR_0',type='BYTE_COLOR',domain='CORNER')
    for poly in mesh.polygons:
        axis=max(range(3),key=lambda k:abs(poly.normal[k]))
        for loop_index in poly.loop_indices:
            p=mesh.vertices[mesh.loops[loop_index].vertex_index].co
            # Imported Blender coordinates are X / -Z / Y in game coordinates.
            if wood: u,v=-p.y*.9,(p.x if axis==2 else p.z)*6
            else:
                a,b=((1,2) if axis==0 else (0,2) if axis==1 else (0,1))
                u,v=p[a]*5,p[b]*5
            uv.data[loop_index].uv=(u,v)
            variation=.955+.025*math.sin(p.x*173+p.y*49)*math.sin(p.z*131-p.y*31)
            colors.data[loop_index].color=(variation,variation,variation,1)
    mesh.uv_layers.active=uv
    mesh.color_attributes.active_color=colors
    for mat in mesh.materials:
        if not mat:continue
        mat.use_nodes=True;nodes=mat.node_tree.nodes;bsdf=next((n for n in nodes if n.type=='BSDF_PRINCIPLED'),None)
        if bsdf:
            base=tuple(bsdf.inputs['Base Color'].default_value)
            color=nodes.new('ShaderNodeVertexColor');color.layer_name='COLOR_0'
            tint=nodes.new('ShaderNodeMixRGB');tint.blend_type='MULTIPLY';tint.inputs[0].default_value=1;tint.inputs[2].default_value=base
            mat.node_tree.links.new(color.outputs['Color'],tint.inputs[1]);mat.node_tree.links.new(tint.outputs['Color'],bsdf.inputs['Base Color'])
            # Vertex multiplication is assigned by Godot after import; glTF
            # retains the original material color and shared finish role.
            mat.node_tree.links.remove(bsdf.inputs['Base Color'].links[0]);bsdf.inputs['Base Color'].default_value=base
            bsdf.inputs['Roughness'].default_value=max(.26,min(.85,bsdf.inputs['Roughness'].default_value))
    obj.select_set(False)

def export(path):
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,export_apply=False,
        export_animations=False,export_cameras=False,export_lights=False,export_extras=False,
        export_normals=True,export_tangents=False,export_materials='EXPORT',export_vertex_color='ACTIVE',
        export_all_vertex_colors=False,export_active_vertex_color_when_no_material=True)

def interchange(index):
    # Godot exports hidden loading props using a newer visibility extension.
    # Blender only needs their geometry; runtime visibility stays procedural.
    path=SOURCE/('%02d.glb'%index); raw=path.read_bytes()
    n=struct.unpack_from('<I',raw,12)[0]; data=json.loads(raw[20:20+n])
    for key in ('extensionsUsed','extensionsRequired'):
        data[key]=[x for x in data.get(key,[]) if x!='KHR_node_visibility']
        if not data[key]:data.pop(key)
    for node in data.get('nodes',[]):
        node.get('extensions',{}).pop('KHR_node_visibility',None)
        if not node.get('extensions'):node.pop('extensions',None)
    payload=json.dumps(data,separators=(',',':')).encode();payload+=b' '*((-len(payload))%4)
    remaining=raw[20+n:]
    result=struct.pack('<III',0x46546c67,2,20+len(payload)+len(remaining))+struct.pack('<II',len(payload),0x4e4f534a)+payload+remaining
    target=SOURCE/('blender-%02d.glb'%index);target.write_bytes(result);return target

textures()
manifest=[]
for index in SELECT:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(interchange(index)))
    for obj in list(bpy.context.scene.objects):
        if obj.type=='MESH': finish_mesh(obj)
    path=OUT/('%02d.glb'%index);export(path)
    triangles=sum(sum(len(p.vertices)-2 for p in obj.data.polygons) for obj in bpy.context.scene.objects if obj.type=='MESH')
    manifest.append({'index':index,'triangles':triangles,'bytes':path.stat().st_size})
    print('ARMORY_ART',index,triangles,path.stat().st_size,flush=True)
if manifest:(ROOT/'qa/armory-art/blender-report.json').write_text(json.dumps(manifest,indent=2))
