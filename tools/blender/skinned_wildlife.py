"""Refine the existing deer, mink and wolf skins without replacing their rigs.

Preserves every named bone and animation track. Subdivision smooths the original
anatomical silhouette; weighted, texture-coloured coat fibres add actual fur
volume, deforming with the original skin. No runtime fur emitter is required.
"""
from pathlib import Path
from random import Random
from math import sin,cos,pi,exp
from mathutils import Vector
import bpy
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/models'; SOURCE=ROOT/'build/blender'
OUT.mkdir(parents=True,exist_ok=True);SOURCE.mkdir(parents=True,exist_ok=True)
R=Random(48193)

def animate_mink():
    arm=next(obj for obj in bpy.context.scene.objects if obj.type=='ARMATURE')
    arm.animation_data_create();bpy.context.scene.render.fps=30
    for name,frames,moving in [('Idle.001',60,False),('Run',24,True)]:
        action=bpy.data.actions.new(name);arm.animation_data.action=action
        for frame in range(0,frames+1,2):
            phase=frame/frames*2*pi
            for bone in arm.pose.bones:
                bone.rotation_mode='XYZ';bone.rotation_euler=(0,0,0);bone.location=(0,0,0)
                if bone.name.startswith(('Front','Back')) and moving:
                    offset=(0 if bone.name.startswith("Front") else pi+.19)+(.37 if bone.name.endswith("_L") else 0)
                    cycle=sin(phase+offset)
                    bone.rotation_euler.x=cycle*(.52 if 'Paw' not in bone.name else -.25)+.14*max(0,cos(phase+offset))
                if bone.name=='Body':
                    bone.location.z=abs(sin(phase))*(.018 if moving else .002)
                    bone.rotation_euler.x=sin(phase*2)*(.083 if moving else .015)
                if bone.name=='Head':bone.rotation_euler.z=sin(phase)*(.047 if moving else .20)
                if bone.name=='Head':bone.rotation_euler.x=sin(phase)*(.035 if moving else .016)
                if bone.name.startswith('Tail'):bone.rotation_euler.z=sin(phase+int(bone.name[-1])*.7)*(.14 if moving else .07)
                bone.keyframe_insert(data_path='rotation_euler',frame=frame,group=bone.name)
                bone.keyframe_insert(data_path='location',frame=frame,group=bone.name)
        track=arm.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
        arm.animation_data.action=None
    for bone in arm.pose.bones:bone.rotation_euler=(0,0,0);bone.location=(0,0,0)

def vertex_colors(obj):
    uv=obj.data.uv_layers.active
    coords={}
    for loop in obj.data.loops:
        if loop.vertex_index not in coords:coords[loop.vertex_index]=uv.data[loop.index].uv.copy() if uv else Vector((0,0))
    image=None
    for material in obj.data.materials:
        if not material or not material.use_nodes:continue
        bsdf=next((n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not bsdf:continue
        for link in bsdf.inputs['Base Color'].links:
            if link.from_node.type=='TEX_IMAGE':image=link.from_node.image;break
        if image:break
    if not image:return lambda index:(.3,.25,.19,1)
    small=image.copy();small.scale(256,256);pixels=list(small.pixels)
    def sample(index):
        uv=coords[index];x=int((uv.x%1)*255);y=int((uv.y%1)*255);at=(y*256+x)*4
        return tuple(pixels[at+i] for i in range(3))+(1,)
    return sample

def marking(p):
    x,y,z=abs(p.x),p.y,p.z
    def spot(a,b,c,rx,ry,rz):
        return exp(-((x-a)/rx)**2-((y-b)/ry)**2-((z-c)/rz)**2)
    saddle=spot(.21,.66,3.06,.61,1.76,.49)
    mantle=spot(.41,-1.04,2.86,.26,.58,.51)
    orbit=spot(.30,-2.02,3.17,.104,.127,.069)
    blaze=spot(.14,-1.99,3.33,.16,.26,.14)
    cheek=spot(.374,-1.91,3.014,.24,.33,.114)
    bib=spot(.22,-1.328,2.33,.46,.42,.55)
    brow=spot(.31,-2.,3.256,.14,.19,.064)
    sock=spot(.3,-.8,.58,.46,.56,.48)+spot(.3,2.09,.48,.46,.51,.48)
    shadow=min(1.,.89*saddle+.69*mantle+orbit+.67*blaze)
    pale=min(1.,cheek+.84*bib+.84*brow+.12*sock)
    return (.48-.395*shadow+.44*pale,.48-.408*shadow+.377*pale,.48-.405*shadow+.264*pale,1.)

def dentition(obj):
    import sys
    sys.path.insert(0,str(Path(__file__).parent))
    from sculpt import Sculpt
    s=Sculpt()
    for side in [-1,1]:
        for i in range(6):
            x=side*(.097+.014*i)
            z=2.351-.056*i
            y=2.647+.039*i
            h=.105 if i==0 else .048
            s.pipe([(x,y+.027,z),(x,y-.031,z),(x*.99,y-h,z-.022)],[.025,.019,.001],'e2d4b5',n=8)
        for i in range(3):
            s.pipe([(side*(.015+i*.026),2.61,2.385),(side*(.015+i*.026),2.565,2.38)],[.016,.009],'dfd5c1',n=7)
    count=len(s.points)
    s.ball((0,2.659,2.164),(.097,.034,.177),'a14951',n=20,m=8)
    for side in [-1,1]:
        s.pipe([(side*.079,2.58,2.302),(side*.086,2.62,2.313),(side*.079,2.66,2.302)],[.023,.015,.001],'eee1c1',n=9)
    mouth=s.finish('Dentition',obj.parent)
    mouth.matrix_local=obj.matrix_local.copy()
    for name,indices in [('Head',range(count)),('Jaw2',range(count,len(s.points)))]:
        mouth.vertex_groups.new(name=name).add(list(indices),1.,'REPLACE')
    mouth.modifiers.new('Mandible','ARMATURE').object=next(m.object for m in obj.modifiers if m.type=='ARMATURE')

def face_map(mesh):
    # Signed distance in orbital radii, following the original rest-space eye.
    layer=mesh.uv_layers.new(name='Orbit',do_init=False)
    for loop in mesh.loops:
        p=mesh.vertices[loop.vertex_index].co
        x,y,z=abs(p.x),p.y,p.z
        u=((x-.32)*.776+(y+2.029)*.631)/.071
        v=(z-3.185)/.052-.24*u
        if abs(x-.32)>.18 or abs(y+2.029)>.19:
            u=6 if u>=0 else -6
            v=6 if v>=0 else -6
        layer.data[loop.index].uv=(.5+min(6,max(-6,u))*.075,.5+min(6,max(-6,v))*.075)
    mesh.uv_layers.active_index=0

def coat(obj,species):
    if not obj.vertex_groups:return
    count=9400 if species=='wolf' else 2100 if species=='deer' else 1730
    length=max(obj.dimensions)*(.009 if species=='wolf' else .0046 if species=='deer' else .006)
    surface=obj.data.uv_layers.active
    source_uv={loop.vertex_index:surface.data[loop.index].uv.copy() for loop in obj.data.loops} if surface else {}
    strand_uv=[]
    sample=vertex_colors(obj);verts=[];faces=[];colors=[];weights=[];normals=[]
    if species=='wolf':
        attr=obj.data.color_attributes.new(name='Mantle',type='FLOAT_COLOR',domain='POINT')
        for v in obj.data.vertices:attr.data[v.index].color=marking(v.co)
        obj.data.color_attributes.active_color=attr
    for i in range(count):
        v=R.choice(obj.data.vertices)
        if not v.groups:continue
        color=sample(v.index)
        if max(color[:3])<.035:continue # Wet eyes/nose retain a smooth surface.
        normal=v.normal.normalized();flow=Vector((0,1,-.25));flow=(flow-normal*flow.dot(normal)).normalized()
        if flow.length<.1:flow=normal.orthogonal().normalized()
        side=normal.cross(flow).normalized();hair=length*R.uniform(.65,1.45);p=v.co+normal*length*.05
        if species=='wolf':
            names=[obj.vertex_groups[g.group].name.lower() for g in v.groups if g.weight>.24]
            hair*=2.45 if any("neck" in name or "tail" in name for name in names) else .43 if any("head" in name or "leg" in name for name in names) else 1
            if v.co.z>3.46:
                hair*=.13
            elif -1.98<v.co.y<-.67 and v.co.z>2.12:
                hair*=.89
                flow=(flow-Vector((0,0,.58))).normalized()
            color=marking(v.co)
            flow=(flow+side*R.uniform(-.18,.18)).normalized()
        at=len(verts)
        glaze=R.uniform(.89,1.04)
        color=tuple(c*glaze for c in color[:3])+(1,)
        strand_uv.extend([source_uv.get(v.index,(0,0))]*3)
        width=.057 if species=='wolf' else .095
        verts.extend([p+side*hair*width,p-side*hair*width,p+flow*hair+normal*hair*(.39 if species=='wolf' else .27)])
        faces.append((at,at+1,at+2));normals.extend([normal]*3)
        for j in range(3):colors.append(tuple(min(1,c*(1.01 if j==2 else .99)) for c in color[:3])+(1,));weights.append([(g.group,g.weight) for g in v.groups])
    mesh=bpy.data.meshes.new(obj.name+'Coat');mesh.from_pydata(verts,[],faces);mesh.update()
    uv=mesh.uv_layers.new(name='FibreRoot')
    for loop in mesh.loops:uv.data[loop.index].uv=strand_uv[loop.vertex_index]
    if species=='wolf':
        dentition(obj)
        face_map(obj.data)
        face_map(mesh)
    mesh.normals_split_custom_set_from_vertices(normals)
    attr=mesh.color_attributes.new(name='Coat',type='FLOAT_COLOR',domain='POINT')
    for dest,color in zip(attr.data,colors):dest.color=color
    mesh.color_attributes.active_color=attr
    fur=bpy.data.objects.new(obj.name+'FurSilhouette',mesh);bpy.context.scene.collection.objects.link(fur)
    fur.parent=obj.parent;fur.matrix_local=obj.matrix_local.copy()
    for group in obj.vertex_groups:fur.vertex_groups.new(name=group.name)
    for index,groups in enumerate(weights):
        for group,weight in groups:fur.vertex_groups[group].add([index],weight,'REPLACE')
    arm=next((m for m in obj.modifiers if m.type=='ARMATURE'),None)
    if arm:
        modifier=fur.modifiers.new('Original skeleton skinning','ARMATURE');modifier.object=arm.object
    material=bpy.data.materials.new(species+' soft coat');material.use_nodes=True
    bsdf=material.node_tree.nodes.get('Principled BSDF');bsdf.inputs['Roughness'].default_value=.96
    color=material.node_tree.nodes.new('ShaderNodeVertexColor');color.layer_name='Coat';material.node_tree.links.new(color.outputs['Color'],bsdf.inputs['Base Color'])
    mesh.materials.append(material)

for species,path in [('wolf','assets/wolf.glb'),('deer','assets/wildlife/deer.glb'),('mink','assets/wildlife/mink.glb')]:
    if "--wolf" in __import__("sys").argv and species!="wolf":continue
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for action in list(bpy.data.actions):bpy.data.actions.remove(action)
    bpy.ops.import_scene.gltf(filepath=str(ROOT/path))
    if species=='mink':animate_mink()
    for obj in list(bpy.data.objects):
        if obj.type=='MESH' and obj.name.startswith('Icosphere') and not obj.vertex_groups:bpy.data.objects.remove(obj,do_unlink=True)
    for obj in list(bpy.context.scene.objects):
        if obj.type!='MESH' or not obj.vertex_groups:continue
        bpy.context.view_layer.objects.active=obj
        bpy.ops.object.select_all(action='DESELECT');obj.select_set(True)
        # The modifier is applied in rest-space before the untouched armature.
        sub=obj.modifiers.new('Anatomical silhouette refinement','SUBSURF');sub.levels=1;sub.render_levels=1
        while obj.modifiers.find(sub.name)>0:bpy.ops.object.modifier_move_up(modifier=sub.name)
        bpy.ops.object.modifier_apply(modifier=sub.name)
        if species=='wolf':
            # Add volume over the blades, tuck up the flanks and taper the
            # muzzle. Keep original texture space and all 32 bone bindings.
            for vertex in obj.data.vertices:
                x,y,z=vertex.co
                def g(a,b,c,d):return exp(-((y-a)/c)**2-((z-b)/d)**2)
                paw=exp(-((z-.124)/.16)**2)
                vertex.co.x=x+(x-(.317 if x>0 else -.317))*paw*.49+x*(.136*g(-1.45,2.92,.35,.41)+.118*g(-.9,2.45,.52,.61)+.157*g(-1.71,3.11,.26,.18)-.059*g(-2.31,2.79,.24,.24))
                vertex.co.z=z+.179*g(-1.62,3.76,.32,.143)+.051*g(-1.98,3.27,.14,.064)+.122*g(-.71,3.20,.49,.28)+.081*g(.917,1.889,.66,.33)
                # Recess the cornea into the brow without moving its projected centre.
                depth=.047*g(-2.021,3.172,.049,.052)*exp(-((abs(x)-.29)/.066)**2)
                vertex.co.x-=depth*(.631 if x>0 else -.631)
                vertex.co.y+=.776*depth
        for face in obj.data.polygons:face.use_smooth=True
        if obj.name.lower() not in ['eyes','horns']:coat(obj,species)
    print('PRESERVED',species,[(obj.name,[bone.name for bone in obj.data.bones]) for obj in bpy.context.scene.objects if obj.type=='ARMATURE'])
    print('ANIMATIONS',species,[action.name for action in bpy.data.actions])
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/(species+'_detailed.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(species+'_detailed.glb')),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_vertex_color='ACTIVE',export_yup=True,export_cameras=False,export_lights=False)
    print('EXPORTED SKIN',species,sum(len(obj.data.polygons) for obj in bpy.context.scene.objects if obj.type=='MESH'))
