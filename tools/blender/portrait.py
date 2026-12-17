"""Build only the head and upper neck from MakeHuman's CC0 topology.

The original assets stay in the git-ignored, non-exported Blender source
directory. Cycles bakes a new UV atlas from just the portrait polygons.
"""
from hashlib import sha256
from zipfile import ZipFile
from urllib.request import urlopen
from sculpt import SOURCE, OUT, bpy, axis, Sculpt
from math import pi, sin

MESH_URL='https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data/'
SKINS_URL='https://files.makehumancommunity.org/asset_packs/skins02/skins02_cc0.zip'

def source(name,url,digest):
    path=SOURCE / name
    if not path.is_file():
        with urlopen(url,timeout=120) as response:
            path.write_bytes(response.read())
    if sha256(path.read_bytes()).hexdigest()!=digest:
        raise ValueError('MakeHuman input checksum mismatch: '+name)
    return path

def build(parent):
    mesh=source('base.obj',MESH_URL+'3dobjs/base.obj','8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c')
    vertices,uv,quads=[],[],[]
    group=''
    for line in mesh.read_text().splitlines():
        if line.startswith('g '): group=line[2:]
        elif line.startswith('v '): vertices.append(list(map(float,line.split()[1:4])))
        elif line.startswith('vt '): uv.append(list(map(float,line.split()[1:3])))
        elif group=='body' and line.startswith('f '):
            quads.append([tuple(int(i)-1 for i in c.split('/')[:2]) for c in line.split()[1:]])
    for name,weight,digest in [('young',.72,'70e228ba7164737dae664454394536fc5935fa48d333c1a97d77e2dc6eacc5f5'),
                               ('old',.28,'b0d2b1d58cba0358af59833740e70229265f7da1c20a11240f4123b7192cfd6d')]:
        filename='caucasian-male-'+name+'.target'
        morph=source(filename,MESH_URL+'targets/macrodetails/'+filename,digest)
        for line in morph.read_text().splitlines():
            if not line or line.startswith('#'): continue
            idx,*offset=line.split()
            for i,d in enumerate(offset):
                vertices[int(idx)][i]+=weight*float(d)
    remap,points,faces,uvs={},[],[],[]
    for quad in quads:
        quad.reverse()  # Face -Z in game. Reverse winding along the reflected axis.
        if any(vertices[i][1]<6.84 for i,_ in quad): continue
        for i,t in quad:
            if i not in remap:
                x,y,z=vertices[i]
                remap[i]=len(points)
                points.append(axis((.127*x,.126*(y-7.92),-.127*(z-.51))))
            uvs.append(uv[t])
        faces.append([remap[i] for i,_ in quad])
    model=bpy.data.meshes.new('Portrait')
    model.from_pydata(points,[],faces)
    for face in model.polygons: face.use_smooth=True
    old=model.uv_layers.new(name='Source')
    for loop,value in zip(old.data,uvs): loop.uv=value
    obj=bpy.data.objects.new('Portrait',model)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent=parent
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    atlas=model.uv_layers.new(name='Portrait')
    model.uv_layers.active=atlas
    atlas.active_render=True
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=False,margin=.009,shape_method='AABB')
    bpy.ops.object.mode_set(mode='OBJECT')
    mat=bpy.data.materials.new('Complexion')
    mat.use_nodes=True
    model.materials.append(mat)
    tree=mat.node_tree
    ref=tree.nodes.new('ShaderNodeUVMap')
    ref.uv_map='Source'
    tex=tree.nodes.new('ShaderNodeTexImage')
    emission=tree.nodes.new('ShaderNodeEmission')
    target=tree.nodes.new('ShaderNodeTexImage')
    tree.links.new(ref.outputs[0],tex.inputs[0])
    tree.links.new(tex.outputs[0],emission.inputs[0])
    tree.links.new(emission.outputs[0],tree.nodes['Material Output'].inputs[0])
    tree.nodes.active=target
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.samples=1
    scene.cycles.use_denoising=False
    archive=source('skins02.zip',SKINS_URL,'1613f1ef3afca53094511d26620ed7cf1d2dedc29ed3d384d60bdebe250698ae')
    with ZipFile(archive) as data:
        for label,asset in [('winter','Jartur_mid_old'),('alder','Aksel_Skin_diffuse'),('cedar','skin_male_african_middleage.png')]:
            dst=SOURCE/(label+'_reference.png')
            dst.write_bytes(data.read(next(n for n in data.namelist() if asset in n)))
            tex.image=bpy.data.images.load(str(dst))
            result=bpy.data.images.new('Face_'+label,768,768,alpha=False)
            result.filepath_raw=str((SOURCE if label=='winter' else OUT)/('face_'+label+'.png'))
            result.file_format='PNG'
            target.image=result
            bpy.ops.object.bake(type='EMIT',margin=5,use_clear=True)
            result.save()
            bpy.data.images.remove(tex.image)
    tree.nodes.remove(tex)
    tree.nodes.remove(ref)
    tree.nodes.remove(emission)
    target.image=bpy.data.images['Face_winter']
    principled=tree.nodes.get('Principled BSDF')
    principled.inputs['Roughness'].default_value=.58
    tree.links.new(target.outputs[0],principled.inputs['Base Color'])
    tree.links.new(principled.outputs[0],tree.nodes['Material Output'].inputs[0])
    model.uv_layers.remove(model.uv_layers['Source'])
    obj.select_set(False)
    # Eyes and brows are inset behind the lid geometry.
    s=Sculpt()
    for side in [-1,1]:
        s.ball((.0372*side,.0208,-.0978),(.019,.0165,.0198),'c3b8a9',0,16,9)
        s.ball((.037*side,.0205,-.1165),(.0075,.0075,.0022),'506358',0,16,7)
        s.ball((.037*side,.0205,-.1183),(.0041,.0042,.001), '1d1716',0,12,6)
        s.ball((.037*side-.0018,.0228,-.1193),(.0013,.0013,.0008),'efefdd',0,6,4)
        for i in range(28):
            f=i/27.0
            x=.014+f*.051
            z=-.131+.030*f**1.7
            h=.041+.007*sin(pi*f)-f*.003
            s.pipe([(side*x,h,z),(side*(x+.006),h+.0043,z+.0018),
                    (side*(x+.008),h+.0058,z+.003)], [.0017,.0013,.00045], '493a30' if i%3 else '614535')
    s.finish('Eyes',parent)
