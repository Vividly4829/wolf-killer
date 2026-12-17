"""Small Blender mesh authoring helpers. Input coordinates are Godot metres (+Y up)."""
from pathlib import Path
import math
from math import pi, sin, cos, tau
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'models'
SOURCE = ROOT / 'build' / 'blender'
OUT.mkdir(exist_ok=True, parents=True)
SOURCE.mkdir(exist_ok=True, parents=True)
(SOURCE / '.gdignore').touch()

def axis(p):
    return p[0], -p[2], p[1]

def tint(color, amount=1):
    return tuple(min(1, int(color[i:i+2], 16) / 255 * amount) for i in (0, 2, 4)) + (1.0,)

def empty(name, p=(0,0,0), parent=None):
    node=bpy.data.objects.new(name,None)
    bpy.context.scene.collection.objects.link(node)
    node.parent=parent
    node.location=axis(p)
    node.empty_display_size=.04
    return node

class Sculpt:
    """All details driven by one joint share one mesh and colour attribute."""
    def __init__(self):
        self.points=[]
        self.faces=[]
        self.color=[]
        self.tags=[]

    def point(self,p,color,tag):
        self.points.append(axis(p))
        self.color.append(color)
        self.tags.append(tag)
        return len(self.points)-1

    def skin(self,rings):
        for lower,upper in zip(rings, rings[1:]):
            for i in range(len(lower)):
                self.faces.append((lower[i-1],upper[i-1],upper[i],lower[i]))
        self.faces.extend((tuple(rings[0]),tuple(reversed(rings[-1]))))

    def loft(self,rows,col,tag=0,n=16,ripple=0,edit=None):
        loops=[]
        for j,row in enumerate(rows):
            y,rx,rz,x,z=(*row,0,0)[:5]
            ring=[]
            for i in range(n):
                a=i*tau/n
                radius=1+ripple*(sin(7*a+2*y)+.45*sin(11*a-4*y)+.32*cos(6*a+j))/2
                p=(x+rx*radius*sin(a),y,z-rz*radius*cos(a))
                value=1+.018*sin(4*a+j*.45)
                if edit:
                    p,value=edit(p,a,j)
                ring.append(self.point(p,tint(col,value),tag))
            loops.append(ring)
        self.skin(loops)

    def ball(self,p,r,col,tag=0,n=10,m=6):
        x,y,z=p
        rx,ry,rz=r
        self.loft([(y+ry*sin(t),rx*cos(t),rz*cos(t),x,z)
                   for t in ((j/m-.5)*(pi-.035) for j in range(m+1))],col,tag,n)

    def pipe(self,pts,r,col,tag=0,n=6):
        path=[Vector(p) for p in pts]
        rings=[]
        right=None
        for i,center in enumerate(path):
            d=(path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized()
            if right is None:
                right=d.orthogonal().normalized()
            right=(right-d*right.dot(d)).normalized()
            normal=d.cross(right)
            width=r if isinstance(r,(float,int)) else r[i]
            rings.append([self.point(center+(right*sin(a)+normal*cos(a))*width,tint(col),tag)
                          for a in [tau*k/n for k in range(n)]])
        self.skin(rings)

    def finish(self,name,parent=None):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(self.points,[],self.faces)
        mesh.validate()
        mesh.update()
        attr=mesh.color_attributes.new(name="Color",type='BYTE_COLOR',domain='POINT')
        for data,col in zip(attr.data,self.color):
            data.color_srgb=col
        mesh.color_attributes.active_color=attr
        uv=mesh.uv_layers.new(name="Weave")
        for loop in mesh.loops:
            idx=loop.vertex_index
            uv.data[loop.index].uv=(self.tags[idx]/8,1)
        for face in mesh.polygons:
            face.use_smooth=len(face.vertices)<=4
        obj=bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent=parent
        material=bpy.data.materials.get("Fieldwork")
        if not material:
            material=bpy.data.materials.new("Fieldwork")
            material.use_nodes=True
            color=material.node_tree.nodes.new("ShaderNodeVertexColor")
            color.layer_name="Color"
            bsdf=material.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs['Roughness'].default_value=.78
            material.node_tree.links.new(color.outputs[0],bsdf.inputs["Base Color"])
        mesh.materials.append(material)
        return obj

def write(name,animated=False):
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',
        export_animations=animated,export_animation_mode='SCENE',export_anim_scene_split_object=False,
        export_frame_range=True,export_force_sampling=True,export_vertex_color='ACTIVE',
        export_extras=False,export_yup=True,export_cameras=False,export_lights=False)
    print("EXPORTED",name, sum(len(m.polygons) for m in bpy.data.meshes))
