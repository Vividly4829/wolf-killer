"""Refine existing authored character silhouettes and bake shared PBR detail.
No subdivision multiplier: original articulation, UV tags and draw batches survive.
"""
import sys,math,hashlib,runpy
from pathlib import Path
import bpy,numpy as np,bmesh
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/models'
BACK=ROOT/'build/blender/character-before'
BACK.mkdir(exist_ok=True,parents=True)
def carve_lantern():
    obj=bpy.data.objects.get('RibbedLantern')
    if not obj:return
    bm=bmesh.new();bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000001)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(obj.data);bm.free()
    shapes=[[(.055,.045),(.205,.035),(.135,.157)],[(-.055,.045),(-.135,.157),(-.205,.035)],
      [(-.024,-.018),(.024,-.018),(0,.027)],
      [(-.205,-.047),(-.14,-.066),(-.105,-.038),(-.06,-.078),(0,-.045),(.045,-.080),(.105,-.045),(.15,-.065),(.205,-.047),(.16,-.145),(.085,-.174),(.05,-.142),(-.01,-.174),(-.065,-.145),(-.12,-.16),(-.17,-.117)]]
    glow_vertices=[];glow_faces=[]
    for shape in shapes:
        n=len(shape);vertices=[(x,depth,y) for depth in [.11,.43] for x,y in shape]
        faces=[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        mesh=bpy.data.meshes.new('CarvingTool');mesh.from_pydata(vertices,[],faces)
        cut=bpy.data.objects.new('CarvingTool',mesh);bpy.context.scene.collection.objects.link(cut)
        bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free()
        bpy.context.view_layer.objects.active=obj
        mod=obj.modifiers.new('Carved rind','BOOLEAN');mod.operation='DIFFERENCE';mod.solver='EXACT';mod.object=cut
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cut,do_unlink=True)
        start=len(glow_vertices);glow_vertices.extend((x,.135,y) for x,y in shape);glow_faces.append(tuple(start+i for i in range(n-1,-1,-1)))
    for p in obj.data.polygons:p.use_smooth=True
    glow=bpy.data.meshes.new('LanternEmbers');glow.from_pydata(glow_vertices,[],glow_faces)
    ember=bpy.data.objects.new('LanternEmbers',glow);bpy.context.scene.collection.objects.link(ember);ember.parent=obj.parent
    # Runtime supplies the same animated ember material used by the attack cue.
    mat=bpy.data.materials.new('LanternEmberBase');mat.diffuse_color=(1,.45,.06,1);glow.materials.append(mat)
# Rebuild the source from its checked-in Blender generator whenever it changes.
# Never use an already finished GLB as input on a fresh checkout: applying this
# sculpt pass twice would shrink shoulders and apply duplicate eyelid morphs.
for stem in ['hunter','festival','wardrobe']:
    src=OUT/(stem+'.glb'); original=BACK/(stem+'.glb')
    generator=ROOT/'tools/blender'/(stem+'.py');stamp=BACK/(stem+'.sha256')
    digest=hashlib.sha256(generator.read_bytes()+(ROOT/'tools/blender/sculpt.py').read_bytes()+((ROOT/'tools/blender/trimmings.py').read_bytes() if stem=='festival' else b'')).hexdigest()
    if not original.exists() or not stamp.exists() or stamp.read_text()!=digest:
        runpy.run_path(str(generator),run_name='__main__')
        original.write_bytes(src.read_bytes());stamp.write_text(digest)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(original))
    if stem=='festival':carve_lantern()
    for obj in bpy.data.objects:
        if obj.type!='MESH':continue
        mesh=obj.data
        for p in mesh.polygons:p.use_smooth=True
        if stem=='hunter':
            if obj.name=='Jacket':
                # Remove the separate broad shoulder-yoke shell whose closed
                # underside made a stiff ledge below the soft stand-up collar.
                bm=bmesh.new();bm.from_mesh(mesh);seen=set();remove=[]
                for vertex in bm.verts:
                    if vertex in seen:continue
                    stack=[vertex];group=[];seen.add(vertex)
                    while stack:
                        v=stack.pop();group.append(v)
                        for edge in v.link_edges:
                            other=edge.other_vert(v)
                            if other not in seen:seen.add(other);stack.append(other)
                    if min(v.co.z for v in group)>.56 and max(v.co.z for v in group)<.64 and max(abs(v.co.x) for v in group)>.20:remove.extend(group)
                bmesh.ops.delete(bm,geom=remove,context='VERTS')
                bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000001)
                bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
                bm.to_mesh(mesh);bm.free()
            for v in mesh.vertices:
                x,y,z=v.co
                if obj.name.startswith('UpperSleeve'):
                    # Anatomical deltoid follows a sloping shoulder; avoid the
                    # old inflated shoulder pad and repeated sausage rings.
                    blend=max(0,min(1,(z+.16)/.20))
                    v.co.x=x*(1-.13*blend);v.co.y=y*(1-.12*blend)
                    if z>0:v.co.z=z*.48
                elif obj.name=='Jacket' and z>.595:
                    v.co.x=x*.88;v.co.y=y*.91
                elif obj.name=='Eyes' and z<.039:
                    cx=.0372 if x>0 else -.0372
                    v.co.x=cx+(x-cx)*.9
                    v.co.y=.0978+(y-.0978)*.90-.0015
                    v.co.z=.0208+(z-.0208)*.78
            if obj.name=='Eyes' and mesh.color_attributes:
                attr=mesh.color_attributes.active_color
                for c in attr.data:
                    if min(c.color_srgb[:3])>.55:c.color_srgb=tuple(q*.75 for q in c.color_srgb[:3])+(1,)
        if stem=='hunter' and obj.name=='Portrait':
            obj.shape_key_add(name='Basis');blink=obj.shape_key_add(name='Blink')
            for v in blink.data:
                x,y,z=v.co;cx=.0372 if x>0 else -.0372
                if abs(x-cx)<.027 and .003<z<.04 and y>.068:
                    weight=math.exp(-((x-cx)/.025)**4)
                    v.co.z=z+(.018-z)*weight*.94
        if stem=='wardrobe' and obj.name=='Shearling':
            # A wool halo with fine curls rather than bright faceted popcorn.
            mod=obj.modifiers.new('Soft fleece','SMOOTH');mod.factor=.36;mod.iterations=2
            bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=mod.name)
        # Soft, irregular surface wear baked into vertex colour complements
        # the shared close-up fibre maps without extra costume draw calls.
        if mesh.color_attributes and obj.name!='Portrait':
            attr=mesh.color_attributes.active_color
            for i,c in enumerate(attr.data):
                vi=i if attr.domain=='POINT' else mesh.loops[i].vertex_index
                x,y,z=mesh.vertices[vi].co
                shade=1+.024*math.sin(x*38+z*23)*math.sin(y*29-z*11)
                c.color_srgb=tuple(min(1,q*shade) for q in c.color_srgb[:3])+(1,)
        # GLTF stores authored custom vertex normals. Preserve those on the
        # imported meshes; rebuilding normals on its split export vertices
        # would turn rounded cloth/skin into faceted polygons.
    bpy.ops.export_scene.gltf(filepath=str(OUT/(stem+'.glb')),export_format='GLB',export_animations=stem=='hunter',export_animation_mode='ACTIONS',export_vertex_color='ACTIVE',export_yup=True,export_cameras=False,export_lights=False)
    print('REFINED',stem)

# Small seamless 512px maps encode tangent relief in RG, tonal grain in B and
# micro-roughness in alpha. Fixed seeds, no external texture or user image.
n=512;y,x=np.mgrid[0:n,0:n].astype(np.float32);r=np.random.default_rng(90218)
for name in ['textile','hide','skin','snow']:
    noise=r.random((n,n)).astype(np.float32)
    if name=='textile':
        weave=np.sin(x*np.pi/4)*np.sin(y*np.pi/4)
        twill=np.sin((x+y)*np.pi/16)
        height=.46+.11*weave+.045*twill+.045*(noise-.5)
        tone=.5+.12*weave+.035*twill+.06*(noise-.5);rough=.88+.07*noise
    elif name=='hide':
        height=.5+.06*np.sin(x*.29+np.sin(y*.11)*2)*np.sin(y*.25)+.06*(noise-.5)
        tone=.51+.08*np.sin(x*.09+y*.13)*np.sin(y*.07)+.04*(noise-.5);rough=.61+.12*noise
    elif name=='skin':
        height=.5+.035*(noise-.5)+.025*np.sin(x*.58)*np.sin(y*.47)
        tone=.5+.02*(noise-.5);rough=.65+.06*noise
    else:
        # Seamless, random packed crystals and shallow granular pores.
        coarse=r.random((64,64)).astype(np.float32).repeat(8,0).repeat(8,1)
        for _ in range(5):coarse=(coarse+np.roll(coarse,1,0)+np.roll(coarse,-1,0)+np.roll(coarse,1,1)+np.roll(coarse,-1,1))/5
        grains=(noise>.91).astype(np.float32)
        height=.5+(noise-.5)*.21+(coarse-.5)*.55+grains*.10
        tone=.52+(coarse-.5)*.7+(noise-.5)*.13-grains*.04
        rough=.93-grains*.24-(coarse-.5)*.04
    dx=np.roll(height,1,1)-np.roll(height,-1,1);dy=np.roll(height,1,0)-np.roll(height,-1,0)
    pixels=np.stack([.5+dx,.5+dy,tone,rough],-1).clip(0,1).astype(np.float32)
    image=bpy.data.images.new('character_'+name,n,n,alpha=True)
    image.colorspace_settings.name='Non-Color'
    image.pixels.foreach_set(pixels.ravel());image.filepath_raw=str(OUT/('character_'+name+'.png'));image.file_format='PNG';image.save()
print('CHARACTER_FINISH_COMPLETE')
