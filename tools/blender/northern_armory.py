"""Blender relief and silhouette pass for the island firearms.
All pieces are formed in the exported local space of their moving parent."""
from math import tau, sin, cos, pi, exp
import bpy,bmesh
from mathutils import Vector
from sculpt import Sculpt,tint

GUNS=(*range(3),*range(4,18),*range(26,38))
# Furniture, inset enamel, figure in the walnut, number of points on the crest.
styles={
 0:('dbb373','305d62','875333',8),1:('cbcac1','7e3423','633325',6),
 2:('f4c071','305452','99532b',8),4:('f4d791','31455a','58352a',5),
 5:('af6742','254a50','7e4026',6),6:('bca478','313744','56322c',6),
 7:('edbe6f','1d4b5e','844631',6),8:('bbccce','29423d','52332a',8),
 9:('e8b06c','842f27','48222a',9),10:('d0c5a1','225961','402e30',4),
 11:('d6a863','873924','824225',5),12:('ecc579','334957','66361b',6),
 13:('c0afa0','273841','755037',4),14:('c29355','423937','503325',4),
 15:('f9c477','23504b','844622',8),16:('d59554','543627','985a32',7),
 17:('b8cdd3','803624','76432c',5),26:('ffa352','117678','563128',10),
 27:('d6bc8c','304450','79372b',4),28:('c1c5bb','456650','553325',6),
 29:('baa575','374448','6b4028',6),30:('f4d894','26446b','734027',8),
 31:('e1af62','63252b','743527',5),32:('cfb49b','28576a','783625',5),
 33:('a4babb','583928','683929',8),34:('cf9351','365756','734729',6),
 35:('d58947','863524','583629',8),36:('ceaa72','384458','66422b',7),
 37:('fec163','137653','4b3222',10)}
# Visual profiles refer to the source model's local coordinates.
tubes={0:(.059,.030,1.24),1:(.044,.032,.54),2:(.073,.023,.90),4:(.059,.024,.39),
 5:(.059,.070,.70),6:(0,.049,.145),7:(.07616,.02,.43),8:(.07616,.02,.39),
 9:(.08704,.023,.41),10:(.0075,.036,.119),11:(.07616,.020,.36),12:(.07616,.020,.38),
 13:(.073,.023,1.08),14:(.073,.023,.94),15:(.073,.029,1.03),16:(.073,.023,.93),
 17:(.073,.033,.86),26:(.059,.03,1.24),27:(.05,.055,.30),28:(.07616,.02,.38),
 29:(.073,.024,1.22),30:(.064,.029,.45),31:(.066,.056,.34),32:(.07616,.02,.36),
 33:(.078,.018,.40),34:(.05,.076,.4),35:(.08,.027,.65),36:(.075,.087,.90),37:(.059,.024,.39)}

def mount(obj,s):
    if not s.faces:return
    mesh=s.finish('Fittings')
    mat=bpy.data.materials.get('armory_chased')
    if not mat:
        mat=bpy.data.materials.new('armory_chased');mat.use_nodes=True
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(1,1,1,1)
        bs.inputs['Metallic'].default_value=.54;bs.inputs['Roughness'].default_value=.37
    mesh.data.materials.clear();mesh.data.materials.append(mat)
    mesh.data.color_attributes.active_color.name='COLOR_0'
    uv=mesh.data.uv_layers.active;uv.name='FinishingUV'
    for loop in mesh.data.loops:
        p=mesh.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=(p.y*4,(p.x+p.z)*9)
    bm=bmesh.new();bm.from_mesh(mesh.data)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(mesh.data);bm.free()
    mesh.matrix_world=obj.matrix_world.copy()
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True);mesh.select_set(True);bpy.context.view_layer.objects.active=obj
    bpy.ops.object.join();obj.select_set(False)

def cuff(s,x,y,z,r,w,col,band,ry=None):
    # A turned sleeve with rolled lips and an enamel channel.
    rings=[]
    for t,h,c in [(-1,-.001,band),(-1,.001,col),(-.79,.0024,col),(-.59,.0014,col),(-.52,.001,band),(.52,.001,band),(.59,.0014,col),(.79,.0024,col),(1,.001,col),(1,-.001,band)]:
        rings.append([s.point((x+(r+h)*sin(a),y+((ry or r)+h)*cos(a),z+t*w),tint(c,.94+.06*cos(4*a)),0) for a in [tau*i/24 for i in range(24)]])
    # Open at both ends, including the stacked and clustered barrels.
    for a,b in zip(rings,rings[1:]+rings[:1]):
        for i in range(len(a)):s.faces.append((a[i-1],b[i-1],b[i],a[i]))

def furniture(obj,s,index,grip):
    # Project the diamond cuts onto each cheek separately. Leave service
    # stocks and plain Navy grips uncheckered.
    if index in [0,7,13,29,36]:return
    for side in (-1,1):
        def surface(u,v):
            if grip:
                rake=.019 if index in [7,11,32] else -.012 if index in [8,12,28] else 0
                z=.04+.023*u-.022*v+rake*(.8-.36*v)
                y=-.103+.04*v
            else:
                z=.087+.047*u
                y=-.015+.016*v-.012*u
            hit,p,_,_=obj.ray_cast(Vector((side*.14,-z,y)),Vector((-side,0,0)))
            if hit:return (p.x+.00017*side,y,z)
        for slope in [-1,1]:
            for k in range(-12,13):
                d=k/13
                w=(1-d*d)**.5
                row=[]
                for j in range(7):
                    t=w*(j/3-1)
                    pt=surface((t+d)*.707,slope*(t-d)*.707)
                    if pt:row.append(pt)
                if len(row)>1:s.pipe(row,.00032,'392518' if slope==1 else '583724',n=4)

def rebuild(index,paths):
    if index not in GUNS:return
    gold,ink,wood,points=styles[index]
    gold='797875';ink='25272b'
    y,r,length=tubes[index]
    objects=sorted([o for o in bpy.context.scene.objects if o.type=='MESH'],key=lambda o:o.name)
    done=set()
    for obj in objects:
        parent=paths[int(obj.name.split('_')[-1])].rsplit('/',1)[0] if '/' in paths[int(obj.name.split('_')[-1])] else ''
        role=obj.data.materials[0].name.split('armory_')[-1].split('.')[0].rstrip('0123456789')
        grip=parent.endswith('SculptedGrip')
        stock=role=='wood' and obj.dimensions.y>.38 and not parent
        s=Sculpt()
        if role in ['wood','steel','silver','edge','brass','black']:
            mat=obj.data.materials[0]
            if not mat.get('northern'):
                mat['northern']=True
                col={'wood':wood,'steel':'292c30','silver':'83817d','edge':'686b6b','brass':'947148','black':'141519'}[role]
                mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=tuple(a**2.2 for a in tint(col)[:3])+(1,)
        if stock or (grip and role in ('ivory','wood','black') and obj.dimensions.z>.14):
            # Round the wrist and thumb swell. Do not move action contacts.
            for v in obj.data.vertices:
                p=v.co
                if grip:
                    p.x*=1+.034*exp(-((p.z+.117)/.044)**2)
                elif p.y<-.065:
                    p.z+=.009*exp(-((p.y+.245)/.064)**2)*max(0,min(1,(p.z+.056)/.085))
                    p.x*=1+.048*exp(-((p.y+.237)/.068)**2)
            obj.data.update();bpy.context.view_layer.update()
            furniture(obj,s,index,grip)
        if role=='bore' and parent not in done and (not parent.endswith('cylinder') or index==6):
            done.add(parent)
            # Narrow ferrules on the old muzzle loaders. Most service
            # barrels are plain blued steel all the way to the crown.
            if index in [0,4,5,30,31]:
                cuff(s,0,y,-length+.009,r,.003,'827260','54483f')
            if index in [7,8,9,11,12,28,32]:
                # Slot and retaining pin on the barrel lug.
                for sign in [-1,1]:
                    x=sign*.026
                    s.pipe([(x,y-.036,-.146),(x+sign*.0015,y-.036,-.146)],.005,'686560',n=16)
                    s.pipe([(x+sign*.0017,y-.039,-.144),(x+sign*.0017,y-.033,-.148)],.00069,'191c20',n=5)
        if index==35 and role=='fuel':
            for z in [-.195,-.365]:cuff(s,0,-.105,z,.063,.013,gold,ink)
        if parent.endswith('breech') and role in ['edge','black']:
            # Rear-facing polished rails are visible along the sights.
            for k in range(6):
                z=-.016+k*.007
                ok,pos,_,_=obj.ray_cast(Vector((0,-z,.16)),Vector((0,0,-1)))
                if ok:s.pipe([(-.015,pos.z,z),(.015,pos.z,z)],.001,gold,n=5)
        if parent.endswith('hammer') and role=='steel':
            for k in range(4):
                z=.008+.003*k
                ok,pos,_,_=obj.ray_cast(Vector((0,-z,.13)),Vector((0,0,-1)))
                if ok:s.pipe([(-.007,pos.z,z),(.007,pos.z,z)],.0011,gold,n=6)
        mount(obj,s)
    if not done:raise RuntimeError('No barrel furniture for '+str(index))
