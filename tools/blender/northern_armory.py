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
    gold,ink,wood,points=styles[index]
    # Ray-project a scalloped cheek rest or palm plate, including the inset
    # border and carved star. The two faces follow the wood independently.
    for sign in (-1,1):
        def at(u,v,d):
            if grip:
                z=.032+.027*u-.024*v
                y=-.091+.058*v
            else:
                z=.241+.082*u
                y=-.046+.052*v-.017*u
            ok,p,_,_=obj.ray_cast(Vector((sign*.22,-z,y)),Vector((-sign,0,0)))
            if not ok:return None
            return (p.x+d*sign,y,z)
        if any(at(cos(i*tau/24),sin(i*tau/24),0) is None for i in range(24)):continue
        loops=[]
        for r,h,col in [(1,-.002,ink),(.99,.0008,gold),(.93,.002,gold),(.87,.0022,ink),(.78,.0028,wood),(.61,.0037,wood),(.52,.004,gold),(.48,.0045,ink),(.28,.005,ink),(.015,.005,gold)]:
            ring=[]
            for j in range(32):
                a=j*tau/32
                q=r*(1-.067*cos(4*a))
                pos=at(q*cos(a),q*sin(a),h)
                if pos is None:return
                ring.append(s.point(pos,tint(col,.88+.12*sin(j*3+index)),0))
            loops.append(ring)
        s.skin(loops)
        for j in range(points):
            a=j*tau/points
            ray=[at(r*cos(a),r*sin(a),.0057) for r in [.045,.175,.39]]
            s.pipe(ray,[.0007,.002 if grip else .0035,.0002],gold,n=5)
        for i in range(12):
            a=i*tau/12
            q=at(.68*cos(a),.68*sin(a),.0036)
            s.ball(q,(.0018,)*3,gold,n=6,m=4)
        if not grip:
            for k in [-1,1]:
                s.pipe([at(.82*cos(a),k*.82*sin(a),.003) for a in [j*pi/24 for j in range(25)]],.0009,gold,n=5)

def chasing(s,index,y,r,length,gold,ink):
    # Faceted raised breech jacket with contrasting edges, a central rib,
    # small inlaid lozenges and recessed longitudinal fields.
    start={0:.025,1:0,2:.21,4:.025,5:.025,6:.0,10:0,26:.025,27:.0,29:.21,
           30:.015,31:.025,33:.12,34:.0,35:.18,36:.07,37:.025}.get(index,.12 if index in (7,8,9,11,12,28,32) else .21)
    span=(length-start)*(.28 if index not in (26,37) else .17)
    for x in ([-.034,.034] if index==1 else [0.]):
        rad=.032 if index==5 else .027 if index==31 else .024 if index==10 else r
        radius_y=.038 if index==10 else rad
        loops=[]
        for t,h,c in [(0,-.001,ink),(0,.003,'485a68'),(.04,.005,gold),(.09,.005,gold),(.115,.003,ink),(.15,.004,'506472'),(.57,.003,'2e4252'),(.83,.002,'445361'),(.88,.003,gold),(.92,.003,gold),(1,-.001,ink)]:
            row=[]
            for j in range(24):
                a=tau*j/24
                flat=.0015*(cos(8*a)+1)
                h2=h+flat+(t*.011 if index in [5,31] else 0)
                row.append(s.point((x+(rad+h2)*sin(a),y+(radius_y+h2)*cos(a),-start-span*t),tint(c,.87+.12*cos(4*a)),0))
            loops.append(row)
        for a,b in zip(loops,loops[1:]+loops[:1]):
            for i in range(len(a)):s.faces.append((a[i-1],b[i-1],b[i],a[i]))
        for side in [-1,1]:
            for j in range(5):
                t=.23+j*.121
                at=Vector((x+side*(rad+.006+(t*.011 if index in [5,31] else 0)),y,-start-t*span))
                s.ball(at,(.0016,.0046,min(.007,span*.053)),gold if j%2==0 else ink,n=6,m=4)
            if span>.08:
                s.pipe([(x+side*rad*.51,y+radius_y*.87+.004,-start-span*t) for t in [.12,.27,.81,.89]],[.001,.0021,.0019,.001],gold,n=6)
    if index in (0,4,5,26,30,31,37):
        # Fine relief across the rear face.
        for k in range(3):
            s.pipe([(0,y-.006+.006*k,-start),(.011,y-.006+.006*k,-start),(.019,y-.006+.006*k,-start)],.0014,gold,n=5)

def rebuild(index,paths):
    if index not in GUNS:return
    gold,ink,wood,points=styles[index]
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
                col={'wood':wood,'steel':'334555','silver':'acbabf','edge':'8295a1','brass':'c28c48','black':'16242c'}[role]
                mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=tuple(a**2.2 for a in tint(col)[:3])+(1,)
        if stock or (grip and role in ('ivory','wood','black') and obj.dimensions.z>.14):
            # Round the wrist and thumb swell. Do not move action contacts.
            for v in obj.data.vertices:
                p=v.co
                if grip:
                    p.x*=1+.102*exp(-((p.z+.117)/.044)**2)
                elif p.y<-.065:
                    p.z+=.009*exp(-((p.y+.245)/.064)**2)*max(0,min(1,(p.z+.056)/.085))
                    p.x*=1+.048*exp(-((p.y+.237)/.068)**2)
            obj.data.update();bpy.context.view_layer.update()
            furniture(obj,s,index,grip)
        if role=='bore' and parent not in done and (not parent.endswith('cylinder') or index==6):
            done.add(parent)
            chasing(s,index,y,r,length,gold,ink)
            for x in ([-.034,.034] if index==1 else [0.]):
                for k,t in enumerate([.072,.208,.618] if index not in [6,10,27,34,36,37] else [.132,.50]):
                    z=-length*(1-t)
                    rad=r
                    if index in [5,31]:
                        rad=r-(r-(.03 if index==5 else .025))*length*t/(length-.025)
                    if index==10:rad=.019
                    if index==27:rad=.051
                    if index==37 and k==1:continue
                    cuff(s,x,y,z,rad,min(.012,length*.028),gold if k!=1 else 'bac7c4',ink if k!=1 else '47352b',.036 if index==10 else None)
                if index not in [5,6,10,27,31,34,36,37]:
                    for side in [-1,1]:
                        for j in range(2):
                            # Two fine twisted wires echo the pattern on the grip.
                            row=[]
                            for l in range(28):
                                t=l/27
                                a=side*1.02+.14*sin(t*points*pi+j*pi)
                                row.append((x+(r+.0005)*sin(a),y+(r+.0005)*cos(a),-length*(.79-.37*t)))
                            s.pipe(row,.00081,gold if j else 'a7b6bc',n=4)
        if parent.endswith('cylinder') and role=='steel' and index!=6:
            rad=.061 if index==9 else .044
            for z in [-1,1]:cuff(s,0,0,z*(.041 if index==9 else .034),rad,.0034,gold,ink)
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
