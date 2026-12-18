"""Offline mammal skinning and coat grooming. Run via wildlife.py and mounts.py.
The single GPU skin keeps the joint names used by the game's damage system.
The shell is sculpted in Godot metres. Fur follows the underlying vertex weights.
"""
import bpy,bmesh,math,random
from math import sin,cos,exp,pi
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from sculpt import Sculpt,axis,tint
import numpy as np

def selected(objects):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]

def add_anatomy(kind):
    spine=bpy.data.objects['Spine']
    head=bpy.data.objects['Head']
    cat=kind.startswith('cat')
    bear=kind in ['bear','polar_bear']
    hare=kind in ['rabbit','wererabbit']
    elk=kind=='moose'
    beast=kind=='werewolf'
    arctic=kind=='polar_bear'
    tone={'polar_bear':'dfdcc8','bear':'5e4535','moose':'594435','cat_black':'353538','cat_silver':'988a77',
          'rabbit':'89745c','wererabbit':'483737','reindeer':'887054','werewolf':'474451'}[kind]
    s=Sculpt()
    # Shoulder muscles, neck mantle, deep chest, gluteal mass and raised withers.
    if bear:
        s.ball((0,1.199,.431),(.436,.455 if not arctic else .383,.51),tone,n=22,m=12)
        s.pipe([(0,1.149,.46),(0,1.149,.738),(0,1.11,.955)],[.39,.323,.24],tone,n=24)
    elif elk:
        s.pipe([(0,1.722,.35),(0,1.783,.636),(0,1.878,.99)],[.4,.354,.269],tone,n=24)
        s.ball((0,2.04,.365),(.313,.339,.463),tone,n=26,m=12)
    elif cat:
        s.pipe([(0,1.424,.443),(0,1.604,.619),(0,1.91,.72)],[.425,.413,.327],tone,n=24)
    elif beast:
        s.pipe([(0,.795,.133),(0,.886,.298),(0,.848,.495)],[.357,.305,.231],tone,n=26)
    elif hare:
        s.ball((0,.479,.296),(.186,.19,.224),tone,n=18,m=10)
    elif kind=='reindeer':
        s.ball((0,1.334,.447),(.33,.395,.447),tone,n=22,m=12)
    s.finish('Foundation',spine)
    for code in ['LF','LR','RF','RR']:
        joint=bpy.data.objects['UpperLeg_'+code]
        side=-1 if code[0]=='L' else 1
        front=code[-1]=='F'
        s=Sculpt()
        width,length,projection={
            'moose':(.147,.483,.24),'bear':(.201,.348,.273),'polar_bear':(.199,.34,.27),
            'cat_black':(.22,.38,.265),'cat_silver':(.22,.38,.265),'werewolf':(.17,.246,.192),
            'reindeer':(.139,.33,.20),'rabbit':(.071,.12,.089),'wererabbit':(.071,.12,.089)}[kind]
        if not front:
            width*=1.15;projection*=1.23
            if hare:width*=1.61;length*=1.6;projection*=1.55
        # The pectoral blade slopes back. The stifle projects forward.
        skew=-1 if front else 1
        s.loft([(length*y,width*w,projection*d,-side*width*x,skew*projection*z)
          for y,w,d,x,z in [(-.76,.54,.43,.0,-.05),(-.44,.78,.69,.03,-.20),(-.12,.95,.88,.12,-.13),
            (.22,1.03,1.06,.24,.01),(.56,.93,.97,.33,.19),(.84,.72,.83,.49,.3),(1.03,.33,.42,.67,.5)]],tone,n=20,ripple=.015)
        s.finish('Foundation_'+code,joint)
    s=Sculpt()
    if bear:
        end=.66 if arctic else .57
        s.ball((0,-.131,end-.113),(.155,.115,.159),'988572' if not arctic else 'd3c6ae',n=22,m=10)
        s.ball((0,-.212,end-.14),(.117,.025,.123),tone,n=18,m=9)
        for side in [-1,1]:
            s.ball((side*.164,.056,.124),(.094,.089,.114),tone,n=22,m=10)
            s.ball((side*.193,-.056,.025),(.115,.156,.162),tone,n=18,m=9)
    if elk:
        s.pipe([(0,-.155,-.012),(0,-.389,-.02),(0,-.564,-.021),(0,-.672,-.022)],[.135,.102,.073,.018],tone,n=16)
        s.ball((0,-.138,.598),(.263,.196,.174),'776052',n=26,m=14)
        s.ball((0,-.287,.44),(.181,.082,.195),'392e22',n=20,m=10)
    if beast:
        for side in [-1,1]:
            s.ball((side*.12,.044,.133),(.096,.115,.143),tone,n=20,m=12)
            s.ball((side*.064,-.068,.406),(.074,.078,.122),'77695f',n=18,m=10)
    if s.points:s.finish('FoundationChin',head)
    s=Sculpt()
    for k in [-1,1]:
        if bear:
            end=.66 if arctic else .57
            s.pipe([(k*.136,-.193,end-.226),(k*.129,-.202,end-.105),(k*.079,-.204,end-.014)],[.002,.009,.004],'231d18',n=6)
            s.pipe([(k*.041,-.13,end+.025),(k*.031,-.084,end+.046),(k*.078,-.069,end+.035)],[.005,.012,.008],'080808',n=8)
            for j in range(17):
                p=Vector((k*.128,-.166+.023*sin(j),end-.063+.061*cos(j*2)))
                s.pipe([p,p+Vector((k*.052,-.013,.018)),p+Vector((k*.108,-.043+.017*sin(j*.79),.029))],[.0016,.001,.0001],'c9b599',n=4)
        if elk:
            s.ball((k*.177,-.14,.721),(.052,.047,.031),'2a211d',n=16,m=9)
            s.pipe([(k*.158,-.18,.749),(k*.199,-.151,.751),(k*.203,-.111,.708)],[.008,.012,.006],'96806c',n=8)
            s.pipe([(k*.124,.219,.136),(k*.212,.219,.152),(k*.268,.175,.114)],[.023,.045,.018],'584637',n=10)
        if cat or hare or beast:
            w,r,h=(.125,.434,-.175) if cat else (.057,.268,-.067) if hare else (.115,.445,-.086)
            for j in range(12):
                root=Vector((k*w,h+.013*sin(j*4),r+.013*cos(j)))
                gap=.17 if cat else .109 if beast else .095
                s.pipe([root,root+Vector((gap*k,.012*sin(j),gap*.36)),root+Vector((gap*1.73*k,.05*sin(j*.54),gap*.29))],[.0011,.0008,.00009],'e5d5b6',n=4)
        if beast:
            # Wrinkled muzzle bridge and wet lower gum.
            for j in range(4):
                s.pipe([(k*.012,.056-j*.013,.269+j*.043),(k*.079,.035-j*.011,.249+j*.043),(k*.128,.008-j*.013,.234+j*.043)],[.006,.01,.004],'605558',n=7)
    if s.points:s.finish('SensoryDetail',head)

def extract_shell(part):
    # Separate the main loft from fine structures such as antlers, lips and
    # eyelids which would disappear at the remesh voxel pitch.
    if part.name.startswith('Foundation'):return part
    bm=bmesh.new();bm.from_mesh(part.data);bm.verts.ensure_lookup_table()
    queue=[bm.verts[0]];keep=set(queue)
    while queue:
        v=queue.pop()
        for edge in v.link_edges:
            u=edge.other_vert(v)
            if u not in keep:keep.add(u);queue.append(u)
    if len(keep)==len(bm.verts):
        bm.free();return part
    for v in bm.verts:v.tag=v in keep
    copy=bm.copy()
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.tag],context='VERTS')
    bm.to_mesh(part.data);bm.free()
    # Copy by connected island because bmesh.tag is runtime-only in some releases.
    copy.verts.ensure_lookup_table()
    first=copy.verts[0];queue=[first];keep={first}
    while queue:
        v=queue.pop()
        for edge in v.link_edges:
            u=edge.other_vert(v)
            if u not in keep:keep.add(u);queue.append(u)
    bmesh.ops.delete(copy,geom=[v for v in copy.verts if v not in keep],context='VERTS')
    shell=part.copy();shell.data=part.data.copy()
    copy.to_mesh(shell.data);copy.free();bpy.context.scene.collection.objects.link(shell)
    return shell
def shade(kind,co,normal,color):
    x,z,h=abs(co.x),-co.y,co.z
    def patch(z0,h0,d,r):return exp(-((z-z0)/d)**2-((h-h0)/r)**2)
    def blend(t,hexcolor):
        nonlocal color
        color=color.lerp(Vector(tint(hexcolor)[:3]),max(0,min(1,t)))
    if kind=='duck':
        blend(.75*patch(.151,.286,.113,.182),'623c29')
    if kind=='goose':
        blend(.6*patch(.15,.29,.22,.14),'bab4aa')
    if kind in ('bear','polar_bear'):
        polar=kind=='polar_bear'
        blend(.76*patch(1.132,1.215,.087,.057)*exp(-((x-.16)/.086)**2),'695648' if polar else '201712')
        blend(.72*patch(1.098,1.292,.119,.053)*exp(-((x-.162)/.097)**2),'d7c8ac' if polar else '926e49')
        blend(.8*patch(1.363,.906,.177,.027),'372922')
        blend(.69*patch(.76,.614,.44,.297),'b4a795' if polar else '241d19')
        blend(.41*patch(-.62,.41,.52,.282),'baa78d' if polar else '201612')
    if kind=='bear':
        blend(.86*patch(1.395,1.015,.239,.145),'ae845c')
        blend(.43*patch(.341,1.459,.447,.203),'a48762')
        blend(.72*patch(.862,.945,.19,.136),'c09973')
    if kind=='moose':
        blend(.87*patch(1.687,1.714,.278,.225),'9e8265')
        blend(.68*patch(.455,2.278,.552,.244),'32271e')
        blend(.85*max(0,1.06-h),'bfb39b')
    if kind=='polar_bear':
        blend(.42*patch(1.497,1.05,.23,.126),'998879')
        blend(.41*patch(.201,.58,.89,.285),'b49f77')
    if kind=='reindeer':
        blend(.89*patch(.46,.843,.305,.231),'f5e5cc')
        blend(.9*patch(-.534,.663,.117,.186),'e8d3b9')
        blend(.75*patch(.89,.966,.134,.115),'3e342e')
    if kind.startswith('cat'):
        striped=sin(z*28+sin(h*6.1)*2.0+sin(z*8+h*9)*.73)
        blend(.66*max(0,striped)**2*min(1,x*3),'211e1e')
        blend(.76*patch(.846,1.571,.293,.52),'d4c4ac' if kind=='cat_silver' else '777574')
    if kind in ['rabbit','wererabbit']:
        blend(.88*patch(.22,.257,.498,.154),'d4bfa3')
        blend(.81*patch(.573,.642,.102,.023),'d3bea4')
        blend(.68*patch(.548,.59,.078,.036),'403223')
    if kind=='werewolf':
        blend(.92*patch(.23,1.024,.66,.244),'201f27')
        blend(.77*patch(.82,.752,.195,.118),'a08e7c')
        blend(.59*patch(.321,.52,.26,.182),'816b5a')
    dark=max(0,min(1,.67-h))* (.27 if kind=='polar_bear' else .58)
    value=(.92+.093*normal.z+.025*sin(h*37+cos(z*19))+ .018*cos(co.x*43+z*24))*(1-dark)
    return color*value

def orbital_detail(kind,body,details):
    # Locate the socket *on the final sculpt*, avoiding buried eyes when the
    # cheekbone or supraorbital ridge has changed shape during remeshing.
    profile={'werewolf':(.121,.843,.962,.039,.52),'moose':(.13,1.186,1.985,.034,.83),
             'bear':(.157,1.125,1.215,.034,.65),'polar_bear':(.157,1.125,1.215,.034,.65),
             'reindeer':(.09,.6,.6*1.9,.018,.83)}
    if kind not in profile:return
    x,z,y,r,slant=profile[kind]
    s=Sculpt()
    for side in [-1,1]:
        out=Vector((slant*side,0,1)).normalized()
        across=Vector((out.z,0,-out.x));up=Vector((0,1,0))
        guess=Vector((side*x,y,z))
        hit,point,normal,face=body.ray_cast(Vector(axis(guess+out*.72)),Vector(axis(-out)))
        if not hit:raise RuntimeError('Missing orbit '+kind)
        pivot=Vector((point.x,point.z,-point.y))
        def local(a,b,d):
            return pivot+r*(across*a+up*b+out*d)
        # Thin reflective cornea, amber radial iris, pupil, lid margins.
        def dome(radius,depth,height,col):
            loops=[]
            for j in range(5):
                t=j/4
                row=[]
                for i in range(24):
                    a=i*math.tau/24
                    u=radius*(1-.992*t)
                    q=local(u*math.cos(a),u*math.sin(a)*.77+.136*side*u*math.cos(a),depth+height*t*(2-t))
                    row.append(s.point(q,tint(col,.88+.16*math.sin(a*9) if col=='99612c' else 1.),0))
                loops.append(row)
            s.skin(loops)
        dome(1.16,-.49,1.16,'231d1d')
        dome(.75,.41,.318,'c68732' if kind=='werewolf' else '99612c')
        dome(.414,.647,.109,'080c0e')
        for sign in [-1,1]:
            pts=[local(1.135*cos(a),sign*.76*sin(a)+.117*side*cos(a),.361*sin(a)-.017) for a in [j*pi/16 for j in range(17)]]
            s.pipe(pts,r*.098,'2a231e',n=6)
        s.ball(local(-.181,.248,.756),(r*.122,r*.128,r*.123),'fffbed',n=8,m=5)
    eyes=s.finish('WetCornea')
    group=eyes.vertex_groups.new(name='Blink' if 'bear' in kind else 'Head');group.add(list(range(len(eyes.data.vertices))),1,'REPLACE')
    details.append(eyes)

def bind(kind):
    if kind not in ['duck','goose']:add_anatomy(kind)
    bpy.context.view_layer.update()
    root=bpy.data.objects['Creature']
    pivots=[obj for obj in bpy.context.scene.objects if obj.type=='EMPTY']
    rig=bpy.data.armatures.new('MammalAnatomy')
    arm=bpy.data.objects.new('Locomotion',rig);bpy.context.scene.collection.objects.link(arm)
    selected([arm]);bpy.ops.object.mode_set(mode='EDIT')
    for joint in pivots:
        b=rig.edit_bones.new(joint.name);b.head=joint.matrix_world.translation;b.tail=b.head+Vector((0,0,.08))
    for joint in pivots:
        if joint.parent:rig.edit_bones[joint.name].parent=rig.edit_bones[joint.parent.name]
    bpy.ops.object.mode_set(mode='OBJECT')
    flesh=[];details=[]
    for obj in list(bpy.context.scene.objects):
        if obj.type!='MESH':continue
        if obj.name.endswith('Fibres'):
            bpy.data.objects.remove(obj,do_unlink=True);continue
        parent=obj.parent.name
        world=obj.matrix_world.copy();obj.parent=None;obj.matrix_world=world
        selected([obj]);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        group=obj.vertex_groups.new(name=parent);group.add(list(range(len(obj.data.vertices))),1,'REPLACE')
        if obj.name.startswith(('Foundation','WaterbirdFace','NeckFeathers','WaterbirdContourFeathers','UpperMuscle','LowerTendon','RabbitCoat','RabbitFace','SculptedCoat','FaceAnatomy','BeastCoat','BeastFace','EquineRibcage','EquineFace','CrestAndNeck')):
            shell=extract_shell(obj);flesh.append(shell)
            if obj!=shell:details.append(obj)
        else:details.append(obj)
    selected(flesh);bpy.ops.object.join()
    obj=bpy.context.object
    bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(obj.data);bm.free()
    points=[v.co.copy() for v in obj.data.vertices];obj.data.calc_loop_triangles()
    triangles=[tuple(t.vertices) for t in obj.data.loop_triangles]
    tree=BVHTree.FromPolygons(points,triangles,all_triangles=True)
    groups=[g.name for g in obj.vertex_groups]
    source=[v.groups[0].group for v in obj.data.vertices]
    colors=[Vector(c.color_srgb[:3]) for c in obj.data.color_attributes['Color'].data]
    size=max(obj.dimensions)
    pitch=size/(178 if 'bear' in kind else 131)
    mod=obj.modifiers.new('Fused anatomy','REMESH');mod.mode='VOXEL';mod.voxel_size=pitch;mod.use_smooth_shade=True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod=obj.modifiers.new('Fascia','SMOOTH');mod.iterations=4;mod.factor=.78
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod=obj.modifiers.new('Near silhouette','DECIMATE')
    budget=25400 if 'bear' in kind else 7300 if kind in ['reindeer','duck','goose'] else 17600 if kind in ['moose','bear','polar_bear','werewolf'] else 11400
    mod.ratio=min(1,budget/(2*len(obj.data.polygons)));mod.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    if 'bear' in kind:
        for v in obj.data.vertices:
            # Leave space for the separate hinged mandible under the maxilla.
            if -v.co.y>1.19 and v.co.z<.96:
                v.co.z+=min(1.,(-v.co.y-1.19)*10)*max(0.,.96-v.co.z)*.64
    obj.vertex_groups.clear()
    for key in groups:obj.vertex_groups.new(name=key)
    for attr in list(obj.data.color_attributes):obj.data.color_attributes.remove(attr)
    paint=obj.data.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
    obj.data.color_attributes.active_color=paint
    for v in obj.data.vertices:
        p,n,face,d=tree.find_nearest(v.co);indices=triangles[face]
        w=barycentric_transform(p,*[points[i] for i in indices],Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1)))
        c=sum((colors[i]*t for i,t in zip(indices,w)),Vector((0,0,0)))
        obj.vertex_groups[source[indices[0]]].add([v.index],1.,'REPLACE')
        paint.data[v.index].color_srgb=tuple(shade(kind,v.co,v.normal,c))+(1,)
    for poly in obj.data.polygons:poly.use_smooth=True
    bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
    bpy.ops.object.vertex_group_smooth(group_select_mode='ALL',factor=.76,repeat=7,expand=0)
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    orbital_detail(kind,obj,details)
    # Guard hairs grow from the final surface, inheriting the *smoothed* weights.
    rng=random.Random(378)
    hair=Sculpt();normals=[];roots=[]
    total=10200 if 'bear' in kind else 510 if kind in ['reindeer','duck','goose'] else 3700 if kind in ['bear','polar_bear','werewolf'] else 2240
    for _ in range(total):
        v=rng.choice(obj.data.vertices);n=v.normal.normalized();p=v.co
        if n.length<.95:continue
        flow=Vector((p.x*.18,.8,-.51 if p.z>size*.32 else -1.65))
        flow=(flow-n*n.dot(flow)).normalized()
        right=n.cross(flow)
        h=pitch*rng.uniform(.73,2.43)*(.48 if -p.y>size*.37 else 1.)
        if 'bear' in kind:
            h*=.87 if -p.y>1.06 or p.z<.26 else 1.78
            flow=(flow+right*rng.uniform(-.28,.28)).normalized()
        color=Vector(paint.data[v.index].color_srgb[:3])*rng.uniform(.73,1.22)
        ids=[]
        for dx,dy,dz,light in [(-.109,0,-.034,.81),(.109,0,-.034,.81),(rng.uniform(-.161,.161),1,.36,1.12)]:
            q=p+h*(right*dx*(.59 if 'bear' in kind else 1)+flow*dy+n*dz)
            ids.append(hair.point((q.x,q.z,-q.y),tuple(color*light)+(1,),0))
            normals.append(n.copy());roots.append(v.index)
        hair.faces.append((ids[0],ids[2],ids[1]))
    fibres=hair.finish('GuardHairs')
    fibres.data.normals_split_custom_set_from_vertices(normals)
    for key in groups:fibres.vertex_groups.new(name=key)
    for index,v in enumerate(roots):
        for weight in obj.data.vertices[v].groups:
            fibres.vertex_groups[weight.group].add([index],weight.weight,'REPLACE')
    selected([obj,fibres]+details);bpy.ops.object.join()
    obj.name='AnatomicalSkin';obj.parent=arm
    while obj.data.uv_layers:obj.data.uv_layers.remove(obj.data.uv_layers[0])
    uv=obj.data.uv_layers.new(name='Grain')
    for loop in obj.data.loops:
        x,y,z=obj.data.vertices[loop.vertex_index].co
        # Directional, rest-space nap with a gradual turn down the flanks.
        uv.data[loop.index].uv=((y-.36*x-.43*z)/size,(z-.31*x+.33*y+.018*sin(y*8))/size)
    obj.modifiers.new('Weighted anatomy','ARMATURE').object=arm
    for pivot in pivots:bpy.data.objects.remove(pivot,do_unlink=True)
    print('SKIN',kind,len(obj.data.vertices),len(obj.data.polygons),len(obj.data.materials),flush=True)

def fur_map(path):
    """Seamless combed fibre, clump and grain texture. All channels share one lookup."""
    rng=np.random.default_rng(64121)
    y,x=np.mgrid[0:512,0:512]/512
    def noise(w,h,u=x,v=y):
        field=rng.uniform(-1,1,(h,w))
        i,j=u*w,v*h
        a=i%1;b=j%1
        i,j=np.floor(i).astype(int)%w,np.floor(j).astype(int)%h
        return (field[j,i]*(1-a)+field[j,(i+1)%w]*a)*(1-b)+(field[(j+1)%h,i]*(1-a)+field[(j+1)%h,(i+1)%w]*a)*b
    offset=.039*noise(3,4)+.009*noise(7,13)+.002*noise(16,26)
    fibre=noise(12,235,x,y+offset)*.57+noise(5,65,x,y+offset)*.26+noise(20,184,x,y+offset)*.21
    grain=.49*noise(3,6)+.34*noise(8,18)+.17*noise(26,59)
    im=bpy.data.images.new('DirectionalNap',512,512,alpha=False)
    im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(np.dstack((.5+.49*fibre,.5+.46*grain,.5+.39*(np.roll(fibre,1,axis=0)-fibre),np.ones_like(x))).astype('float32').ravel())
    im.filepath_raw=str(path);im.file_format='PNG';im.save();bpy.data.images.remove(im)
