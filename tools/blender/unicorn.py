"""Original equine study: continuous anatomy, articulated skin and combed hair.

Authoring coordinates are Godot metres, +Z forwards. A compact armature drives
the whole animal; the opaque mane/tail locks use blended skin weights, never
runtime particles or hundreds of independently drawn hair objects.
"""
from pathlib import Path
import sys, math, colorsys, random
sys.path.insert(0,str(Path(__file__).resolve().parent))
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from sculpt import Sculpt,empty,axis,write,tint
from wildlife import reset,leaf
R=random.Random(38112)
PI=math.pi
HORSE="--horse" in sys.argv

def catmull(rows,steps=4):
    out=[]
    for i in range(len(rows)-1):
        a,b,c,d=rows[max(i-1,0)],rows[i],rows[i+1],rows[min(i+2,len(rows)-1)]
        for j in range(steps):
            t=j/steps
            out.append(tuple(.5*((2*b[k])+(-a[k]+c[k])*t+(2*a[k]-5*b[k]+4*c[k]-d[k])*t*t+(-a[k]+3*b[k]-3*c[k]+d[k])*t*t*t) for k in range(len(b))))
    return out+[rows[-1]]

def surface(s,rows,coat='e9e7df',n=36):
    rings=[]
    for z,rx,ry,y in catmull(rows):
        ring=[]
        for i in range(n):
            a=i*math.tau/n;x=math.sin(a)*max(.003,rx);v=y+math.cos(a)*max(.003,ry)
            shade=.95+.045*math.cos(a)+.014*math.sin(z*11+a*5)
            ring.append(s.point((x,v,z),tint(coat,shade),0))
        rings.append(ring)
    s.skin(rings)

def loft(s,rows,*args,**kwargs):
    s.loft(list(reversed(rows)) if rows[0][0]>rows[-1][0] else rows,*args,**kwargs)

def finish(s,name,parent,material=None):
    obj=s.finish(name,parent)
    if material:obj.data.materials.clear();obj.data.materials.append(material)
    return obj

def pbr(name,color,metal=0,rough=.5):
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    node=mat.node_tree.nodes.get('Principled BSDF');node.inputs['Base Color'].default_value=tint(color)
    node.inputs['Metallic'].default_value=metal;node.inputs['Roughness'].default_value=rough
    if name in ['EquineCoat','RainbowHair']:
        paint=mat.node_tree.nodes.new('ShaderNodeVertexColor');paint.layer_name='Color';mat.node_tree.links.new(paint.outputs['Color'],node.inputs['Base Color'])
    return mat

def hoof(joint,code):
    s=Sculpt()
    loft(s,[(0,.078,.098,0,.037),(.012,.087,.107,0,.037),(.033,.087,.104,0,.036),(.098,.072,.078,0,.016),(.123,.068,.063,0,.006)],'443c37',n=28,ripple=.012)
    loft(s,[(.107,.075,.076,0,.011),(.126,.072,.071,0,.009),(.144,.062,.062,0,.001)],'786656',n=28)
    for i in range(22):
        a=-PI*.66+i*PI*1.32/21
        s.pipe([(math.sin(a)*.071,.106,.015+math.cos(a)*.076),(math.sin(a)*.087,.026,.036+math.cos(a)*.105)],.001,'75695f',n=4)
    finish(s,'Hoof_'+code,joint,COAT)

def leg(root,code,front,side):
    hip=(side*.198,1.36,.645) if front else (side*.214,1.36,-.739)
    upper=empty('UpperLeg_'+code,hip,root);s=Sculpt()
    if front:
        rows=[(.255,.12,.145,-side*.036,-.126),(.11,.187,.254,0,-.081),(-.09,.166,.195,0,-.022),(-.215,.122,.141,0,-.082),(-.30,.104,.122,0,-.099),(-.46,.075,.089,0,-.065),(-.64,.052,.062,0,-.008),(-.703,.064,.072,0,.013),(-.765,.046,.055,0,.012)]
        knee=(-.70,.013)
    else:
        rows=[(.29,.138,.19,-side*.03,-.02),(.081,.227,.334,0,-.013),(-.105,.202,.288,0,.012),(-.295,.166,.217,0,.088),(-.368,.125,.159,0,.112),(-.492,.092,.127,0,.043),(-.625,.064,.108,0,-.065),(-.676,.061,.095,0,-.103),(-.758,.049,.054,0,-.083)]
        knee=(-.68,-.085)
    loft(s,catmull(rows,3),'cec9be',n=26,ripple=.016)
    finish(s,'UpperAnatomy_'+code,upper,COAT)
    lower=empty('LowerLeg_'+code,(0,knee[0],knee[1]),upper);s=Sculpt()
    dz=.017 if front else .11
    h=1.36+knee[0]
    loft(s,catmull([(.049,.046,.053,0,0),(-.023,.058,.063,0,0),(-.112,.039,.048,0,dz*.14),(-h+.32,.036,.042,0,dz*.54),(-h+.246,.054,.064,0,dz*.63-.022),(-h+.191,.046,.049,0,dz*.76-.009),(-h+.116,.061,.065,0,dz+.012),(-h+.088,.062,.063,0,dz+.015)],3),'bdb9b4',n=20,ripple=.012)
    for x in [-.021,.021]:
        s.pipe([(x,-.045,-.037),(x,-.162,dz*.26-.038),(x,-h+.235,dz*.63-.058)],[.018,.012,.015],'b7b2aa',n=7)
    finish(s,'Tendons_'+code,lower,COAT)
    paw=empty('Paw_'+code,(0,-h,dz),lower);hoof(paw,code)

def skin():
    bpy.context.view_layer.update();pivots=[o for o in bpy.context.scene.objects if o.type=='EMPTY']
    positions={o.name:o.matrix_world.translation.copy() for o in pivots};parents={o.name:o.parent.name if o.parent else None for o in pivots}
    data=bpy.data.armatures.new('EquineAnatomy');arm=bpy.data.objects.new('UnicornArmature',data);bpy.context.scene.collection.objects.link(arm)
    bpy.ops.object.select_all(action='DESELECT');arm.select_set(True);bpy.context.view_layer.objects.active=arm;bpy.ops.object.mode_set(mode='EDIT')
    for name,p in positions.items():
        bone=data.edit_bones.new(name);bone.head=p;bone.tail=p+Vector((0,0,.12))
    for name,parent in parents.items():
        if parent:data.edit_bones[name].parent=data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT');parts=[]
    for obj in list(bpy.context.scene.objects):
        if obj.type!='MESH':continue
        parent=obj.parent.name;matrix=obj.matrix_world.copy();kind='tail' if obj.name=='SilkenTail' else 'mane' if obj.name=='CombedRainbowMane' else ''
        obj.parent=None;obj.matrix_world=matrix
        bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        if parent in ['Head','Neck'] and obj.name.startswith('FittedBridle'):
            for name in ['Head','Neck','Spine']:obj.vertex_groups.new(name=name)
            for v in obj.data.vertices:
                f=max(0.,min(1.,(.98+v.co.y)/.7))
                obj.vertex_groups['Head'].add([v.index],1-f,'REPLACE')
                obj.vertex_groups['Spine'].add([v.index],f,'REPLACE')
        elif not kind:
            group=obj.vertex_groups.new(name=parent);group.add(list(range(len(obj.data.vertices))),1,'REPLACE')
        else:
            names=['Tail','Tail1','Tail2','Tail3'] if kind=='tail' else ['Neck','Mane1','Mane2']
            for name in names:obj.vertex_groups.new(name=name)
            for v in obj.data.vertices:
                if kind=='tail': t=max(0,min(2.999,(1.40-v.co.z)/1.42*3))
                else:t=max(0,min(1.999,abs(v.co.x)/.36*2))
                index=int(t);fraction=t-index
                obj.vertex_groups[names[index]].add([v.index],1-fraction,'REPLACE');obj.vertex_groups[names[index+1]].add([v.index],fraction,'REPLACE')
        parts.append(obj)
    # Union the neck, body and limbs into a single organic skin. Transfer the
    # already-authored rig weights and coat paint barycentrically from the
    # anatomical source so the joints bend continuously, without pipe seams.
    organic=[o for o in parts if o.name.startswith(('Thorax','ArchedNeck','FaceAndMuzzle','UpperAnatomy','Tendons'))]
    remainder=[o for o in parts if o not in organic]
    bpy.ops.object.select_all(action='DESELECT')
    for obj in organic:obj.select_set(True)
    bpy.context.view_layer.objects.active=organic[0];bpy.ops.object.join();flesh=bpy.context.object
    flesh.data.calc_loop_triangles();vertices=[v.co.copy() for v in flesh.data.vertices];triangles=[tuple(t.vertices) for t in flesh.data.loop_triangles]
    tree=BVHTree.FromPolygons(vertices,triangles,all_triangles=True)
    groups=[g.name for g in flesh.vertex_groups];weights=[[(g.group,g.weight) for g in v.groups] for v in flesh.data.vertices]
    colors=[tuple(c.color_srgb) for c in flesh.data.color_attributes['Color'].data]
    mod=flesh.modifiers.new('Continuous anatomical sculpture','REMESH');mod.mode='VOXEL';mod.voxel_size=.014;mod.use_smooth_shade=True;bpy.ops.object.modifier_apply(modifier=mod.name)
    smooth=flesh.modifiers.new('Soft anatomical transitions','SMOOTH');smooth.factor=.7;smooth.iterations=4;bpy.ops.object.modifier_apply(modifier=smooth.name)
    # Cut actual lateral breathing cavities into the sculpted muzzle.
    for side in [-1,1]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=12,location=positions['Head']+Vector(axis((side*.144,-.402,.551))))
        cutter=bpy.context.object;cutter.rotation_euler.x=.52;cutter.scale=(.031,.028,.048)
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        bpy.context.view_layer.objects.active=flesh
        carve=flesh.modifiers.new('Recessed nostril','BOOLEAN');carve.operation='DIFFERENCE';carve.solver='EXACT';carve.object=cutter
        bpy.ops.object.modifier_apply(modifier=carve.name);bpy.data.objects.remove(cutter,do_unlink=True)
    reduce=flesh.modifiers.new('Silhouette preserving game topology','DECIMATE');reduce.ratio=.235;reduce.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=reduce.name)
    flesh.vertex_groups.clear()
    for name in groups:flesh.vertex_groups.new(name=name)
    for attr in list(flesh.data.color_attributes):flesh.data.color_attributes.remove(attr)
    paint=flesh.data.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT');flesh.data.color_attributes.active_color=paint
    for v in flesh.data.vertices:
        point,normal,face,distance=tree.find_nearest(v.co);triangle=triangles[face]
        factors=barycentric_transform(point,*[vertices[i] for i in triangle],Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1)))
        influence={};color=[0,0,0,0]
        for i,weight in zip(triangle,factors):
            for group,value in weights[i]:influence[group]=influence.get(group,0)+value*weight
            for channel in range(4):color[channel]+=colors[i][channel]*weight
        for group,value in influence.items():
            if value>.001:flesh.vertex_groups[group].add([v.index],value,'REPLACE')
        x,z,y=abs(v.co.x),-v.co.y,v.co.z
        def gauss(z0,y0,w,h):
            return math.exp(-((z-z0)/w)**2-((y-y0)/h)**2)
        # Rest-space coat markings remain fixed during skin deformation.
        shade=.99-.18*gauss(1.125,2.275,.102,.083)-.13*gauss(1.046,2.028,.133,.173)
        shade-=.26*gauss(.05,.81,.61,.234)+.14*gauss(-.42,1.2,.14,.23)
        shade-=.16*gauss(.46,1.42,.106,.29)+.11*gauss(-.92,1.28,.135,.29)
        shade-=.36*math.exp(-((y-.44)/.34)**2)
        shade+=.02*math.sin(z*28+math.sin(y*34))*math.cos(41*y+23*x)
        muzzle=gauss(1.49,1.825,.195,.136)
        shade*=1-.31*muzzle
        if HORSE:
            # Seal bay, dark points, copper flanks and a narrow interrupted blaze.
            warm=.52+.48*min(1,max(0,(y-.65)*2))
            base=(.51*warm,.274*warm,.166*warm)
            if x<.024+.008*math.sin(y*43) and z>1.125 and y>1.938:
                base=(.82,.747,.64)
            color=[c*shade for c in base]+[1.]
        else:
            grey=.93+.042*math.cos(19*z+math.sin(8*y))*.34
            soot=1-.49*muzzle-.18*gauss(1.122,2.27,.067,.052)
            color=[min(1.,c*shade*soot*grey) for c in (1,.983,.938)]+[1.]
        paint.data[v.index].color_srgb=color
    # Blend the transferred vertex groups across joints, keeping the muzzle
    # and feet rigid. This avoids hard folds at the sternum and scapula.
    bpy.context.view_layer.objects.active=flesh
    bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
    bpy.ops.object.vertex_group_smooth(group_select_mode='ALL',factor=.85,repeat=9,expand=0)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    uv=flesh.data.uv_layers.new(name="CoatGrain")
    for loop in flesh.data.loops:
        x,ny,y=flesh.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=(.48-.23*ny+.074*x,.08+.32*y+.043*x)
    flesh.data.materials.clear();flesh.data.materials.append(COAT)
    for face in flesh.data.polygons:face.use_smooth=True
    parts=remainder+[flesh]
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts:obj.select_set(True)
    bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join();obj=bpy.context.object;obj.name='UnicornSkin';obj.parent=arm
    obj.data.validate(verbose=False,clean_customdata=False);obj.data.update()
    mod=obj.modifiers.new('Equine weighted skin','ARMATURE');mod.object=arm
    for pivot in pivots:bpy.data.objects.remove(pivot,do_unlink=True)
    print('UNICORN_BUDGET',len(obj.data.vertices),'vertices',len(obj.data.polygons),'polygons',len(data.bones),'bones')

reset();COAT=pbr('EquineCoat','e9e7df',0,.63);HAIR=pbr('RainbowHair','ffffff',.12,.40);EYE=pbr('CornealGloss','131c22',0,.12);HORN=pbr('SpiralIvory','e8ddb7',.36,.27)
root=empty('Creature');body=empty('Spine',(0,0,0),root);s=Sculpt()
surface(s,[(-1.154,.046,.085,1.37),(-1.094,.215,.321,1.351),(-.939,.382,.42,1.375),(-.732,.435,.472,1.382),(-.48,.394,.40,1.416),(-.264,.37,.388,1.405),(.046,.417,.452,1.38),(.296,.398,.466,1.39),(.545,.388,.479,1.417),(.749,.34,.411,1.375),(.866,.218,.263,1.341),(.931,.055,.11,1.348)])
for side in [-1,1]:
    # Pectorals and the oblique plane of the shoulder blade.
    s.pipe([(side*.217,1.78,.337),(side*.301,1.55,.525),(side*.287,1.31,.707),(side*.171,1.115,.724)],[.064,.124,.133,.105],'dedad1',n=22)
    s.ball((side*.125,1.17,.739),(.155,.196,.154),'d9d6cd',n=22,m=14)
    s.pipe([(side*.15,1.763,-.735),(side*.292,1.529,-.908),(side*.302,1.214,-.92)],[.096,.145,.087],'e2ddd1',n=20)
finish(s,'ThoraxAndHaunches',body,COAT)
neck=empty('Neck',(0,1.46,.61),body);s=Sculpt()
loft(s,catmull([(-.24,.221,.217,0,.047),(.014,.312,.371,0,-.019),(.235,.296,.383,0,-.005),(.415,.235,.318,0,.099),(.632,.18,.245,0,.209),(.788,.147,.221,0,.303),(.877,.131,.171,0,.361),(.925,.093,.106,0,.407)],4),'e7e5de',n=36,ripple=.01)
for side in [-1,1]:
    s.pipe([(side*.205,.105,.175),(side*.183,.308,.304),(side*.148,.509,.378),(side*.116,.697,.414)],[.056,.05,.031,.016],'dad8d0',n=12)
finish(s,'ArchedNeck',neck,COAT)
head=empty('Head',(0,.80,.375),neck);s=Sculpt()
surface(s,[(-.153,.081,.119,.012),(-.086,.152,.204,-.019),(.02,.184,.257,-.047),(.129,.176,.248,-.085),(.218,.143,.199,-.153),(.297,.118,.159,-.236),(.394,.108,.135,-.315),(.486,.12,.125,-.393),(.559,.104,.095,-.428),(.595,.069,.042,-.441)],n=38)
s.ball((0,-.432,.511),(.133,.097,.105),'968f89',n=26,m=14)
s.ball((0,-.518,.446),(.107,.06,.101),'b1aaa2',n=24,m=12)
for side in [-1,1]:
    s.ball((side*.095,-.147,.019),(.095,.152,.143),'dbd8cf',n=26,m=15)
    s.pipe([(side*.136,-.08,.18),(side*.109,-.193,.305),(side*.094,-.314,.421)],[.025,.019,.012],'c5bfb3',n=10)
    s.ball((side*.103,-.408,.534),(.043,.058,.063),'776f6c',n=22,m=12)
    s.ball((side*.155,.012,.137),(.045,.052,.066),'aba398',n=22,m=12)
finish(s,'FaceAndMuzzle',head,COAT)
for side in [-1,1]:
    s=Sculpt()
    # A sloping almond orbit, black lid margins and fine upper lashes.
    s.ball((side*.191,.004,.146),(.022,.025,.039),'28190f',n=22,m=12)
    s.ball((side*.125,-.401,.544),(.012,.029,.032),'130f10',n=18,m=10)
    finish(s,'LivingEye',head,EYE)
    s=Sculpt()
    s.ball((side*.213,.016,.157),(.0024,.0035,.0056),'fffef5',n=9,m=5)
    s.ball((side*.211,.013,.166),(.0018,.0016,.0021),'cee2ef',n=8,m=4)
    for sign in [1,-1]:
        edge=[(side*(.189+.019*math.sin(a)),.006+sign*.023*math.sin(a)+.008*math.cos(a),.144-.047*math.cos(a)) for a in [j*PI/14 for j in range(15)]]
        s.pipe(edge,.0055,'403a35',n=7)
    for i in range(10):
        a=.16+i*.263
        p=Vector((side*(.189+.019*math.sin(a)),.006+.023*math.sin(a)+.008*math.cos(a),.144-.047*math.cos(a)))
        s.pipe([p,p+Vector((side*.016,.007,-.006))],[.0016,.0003],'211e1d',n=4)
    s.pipe([(side*.138,-.439,.527),(side*.145,-.412,.52),(side*.134,-.378,.542),(side*.118,-.377,.572)],[.003,.008,.007,.002],'80716b',n=8)
    s.pipe([(side*.083,-.486,.574),(side*.110,-.479,.519),(side*.106,-.463,.45),(side*.083,-.413,.38)],[.004,.006,.005,.001],'332829',n=7)
    for i in range(12):
        p=Vector((side*.096,-.464-R.random()*.026,.447+R.random()*.077))
        s.pipe([p,p+Vector((side*R.uniform(.018,.04),-.026,R.uniform(.038,.07)))],[.00065,.0001],'938779',n=4)
    finish(s,'LidsAndWhiskers',head,COAT)
    ear=empty('Ear_L' if side<0 else 'Ear_R',(side*.109,.144,-.062),head);s=Sculpt()
    loft(s,[(0,.048,.044,0,0),(.066,.059,.043,side*.012,0),(.136,.041,.033,side*.033,.009),(.201,.008,.009,side*.042,.034)],'c6bdb1',n=20)
    leaf(s,(0,.025,.046),(side*.043,.192,.04),.042,'675750',.011,n=14)
    finish(s,'EarShell',ear,COAT)
s=Sculpt();loft(s,[(i*.026,.066*(1-i/23)**.8, .066*(1-i/23)**.8,0,.13+i*.010) for i in range(24)],'e4ddb9',n=28)
pts=[];radii=[]
for i in range(125):
    t=i/124;a=t*math.tau*3.4;r=.068*(1-t)**.8;pts.append((math.cos(a)*r,t*.598,.13+t*.23+math.sin(a)*r));radii.append(.010*(1-t)+.001)
s.pipe(pts,radii,'d2bc76',n=7);horn=empty('Horn',(0,.16,.02),head);finish(s,'SpiraledIvoryHorn',horn,HORN)
for side,letter in [(-1,'L'),(1,'R')]:
    leg(body,letter+'F',True,side);leg(body,letter+'R',False,side)
empty('Mane1',(.14,.48,.02),neck);empty('Mane2',(.30,.22,-.13),bpy.data.objects['Mane1'])
def lock(s,path,width,color,side):
    # One double-sided tapered sheet per lock with a specular central ridge.
    prev=None
    for j,p in enumerate(path):
        t=j/(len(path)-1)
        v=Vector(p)
        tangent=(Vector(path[min(len(path)-1,j+1)])-Vector(path[max(0,j-1)])).normalized()
        across=Vector(side);across=(across-tangent*across.dot(tangent)).normalized()
        normal=tangent.cross(across)
        w=width*(1-.985*t**1.35)*(1+.18*math.sin(PI*t))
        row=[]
        for k in [-1,0,1]:
            shade=(.56+.38*math.sin(PI*t*.76))*(1 if k==0 else .77)
            row.append(s.point(v+across*(k*w)+normal*(.27*w if k==0 else 0),tuple(c*shade for c in color)+(1,),0))
        if prev:
            for k in range(2):s.faces.append((prev[k],prev[k+1],row[k+1],row[k]))
        prev=row

HAIR.use_backface_culling=False
s=Sculpt()
for side in [-1,1]:
    for strand in range(198):
        along=R.random()
        layer=R.random()
        length=R.uniform(.319,.601) if not HORSE else R.uniform(.21,.396)
        ry=.332+along*.596
        rz=-.278+along*.569
        hue=(.78-along*.88+.028*math.sin(along*23)+R.uniform(-.025,.025))%1
        color=colorsys.hsv_to_rgb(hue,.67,R.uniform(.79,1.18))
        wave=R.random()*1.7+along*18
        path=[]
        for j in range(13):
            t=j/12
            x=.017+(.335-.153*along+.05*layer)*math.sin(min(t*1.85,1)*1.57)+.023*math.sin(t*7+wave)
            y=ry+.058*math.sin(t*PI*1.56)-length*t**1.46+.027*math.sin(8*t+wave)
            z=rz-.22*t-.105*layer*t-.08*t*t*math.sin(wave)+.044*math.sin(t*8+wave)
            path.append((side*x,y,z))
        lock(s,path,R.uniform(.009,.032),color,(0,.16,1))
finish(s,'CombedRainbowMane',neck,HAIR)
tail=empty('Tail',(0,1.42,-1.05),body);empty('Tail1',(0,-.32,-.32),tail);empty('Tail2',(0,-.40,-.15),bpy.data.objects['Tail1']);empty('Tail3',(0,-.37,-.07),bpy.data.objects['Tail2'])
s=Sculpt()
for strand in range(218):
    a=R.random()*math.tau
    color=colorsys.hsv_to_rgb((.43+.401*math.sin(a)+R.uniform(-.02,.02))%1,.69,R.uniform(.75,1.05))
    length=R.uniform(.923,1.295);w=R.uniform(.06,.187);sweep=R.uniform(.25,.49)
    path=[]
    for j in range(15):
        t=j/14;width=.038+w*math.sin(t*2.4)
        path.append((math.sin(a)*width+.047*math.sin(7*t+a),-.96*length*t**1.3+.048*math.sin(6*t+a),math.cos(a)*width-.035-sweep*math.sin(t*1.32)-.095*math.sin(t*5+a*.46)))
    lock(s,path,R.uniform(.011,.036),color,(math.cos(a),0,-math.sin(a)))
finish(s,'SilkenTail',tail,HAIR)
s=Sculpt()
for strand in range(78):
    a=R.random();length=R.uniform(.17,.271)
    path=[]
    for j in range(11):
        t=j/10
        path.append(((a-.5)*.19+.065*math.sin(t*4+a*3),.184+.04*math.sin(t*4)-t**1.7*length,-.035+.327*t+.044*math.sin(t*3)))
    lock(s,path,.015,colorsys.hsv_to_rgb(.76+a*.17,.49,.95),(1,0,0))
finish(s,'RainbowForelock',head,HAIR)
if HORSE:
    bpy.data.objects.remove(bpy.data.objects['SpiraledIvoryHorn'],do_unlink=True)
    for obj in list(bpy.context.scene.objects):
        if obj.type!='MESH':continue
        attr=obj.data.color_attributes.get('Color')
        if not attr:continue
        hair=obj.data.materials[0]==HAIR
        for vertex in attr.data:
            old=vertex.color_srgb;value=.90+.10*sum(old[:3])/3
            if not hair:continue
            base=(.132,.09,.071)
            vertex.color_srgb=tuple(c*value for c in base)+(1,)
    # Fitted raised pommel/cantle, saddle flaps, girth and fine bridling.
    leather=pbr('Saddle leather','241b16',0,.8)
    leather.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.093,.043,.018,1)
    iron=pbr('Bridle iron','383d42',.8,.4)
    iron.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.45,.276,.109,1)
    s=Sculpt()
    surface(s,[(-.43,.29,.035,1.83),(-.34,.34,.045,1.84),(-.12,.33,.035,1.86),(.10,.31,.04,1.87),(.23,.28,.06,1.88)],'281c16',n=28)
    for z in [-.31,.16]:
        s.pipe([(-.30,1.85,z),(-.19,1.902,z),(0,1.935,z),(.19,1.902,z),(.30,1.85,z)],[.045,.05,.05,.05,.045],'302219',n=10)
    for side in [-1,1]:
        leaf(s,(side*.27,1.85,.05),(side*.47,1.31,-.05),.16,'302219',.018,n=14)
        s.pipe([(side*.31,1.78,.04),(side*.46,1.48,.04),(side*.39,1.06,.04)],.028,'302219',n=8)
        for z in [-.25,-.203,-.153]:
            s.pipe([(side*.26,1.84,z),(side*.429,1.55,z),(side*.451,1.33,z),(side*.391,1.111,z),(side*.24,.994,z),(0,.928,z)],.027,'402119',n=9)
        for z in [-.18,.136]:
            s.pipe([(side*.26,1.83,z),(side*.449,1.43,z),(side*.477,1.07,z-.084)],.014,'37201a',n=7)
    finish(s,'FittedSaddle',body,leather)
    s=Sculpt()
    for side in [-1,1]:
        s.pipe([(side*.13,.12,-.10),(side*.193,-.052,.054),(side*.132,-.321,.421),(side*.14,-.45,.461)],.012,'281c16',n=8)
        s.pipe([(side*.14,-.45,.461),(side*.233,-.426,.244),(side*.286,-.361,-.002),(side*.304,-.315,-.258),(side*.293,-.288,-.521),(side*.221,-.271,-.651),(0,-.239,-.666)],.008,'281c16',n=8)
    s.pipe([(-.14,-.312,.425),(0,-.224,.46),(.14,-.312,.425)],.013,'281c16',n=8)
    finish(s,'FittedBridle',head,leather)
    s=Sculpt()
    for side in [-1,1]:
        pts=[(side*.14,-.449+math.sin(i*math.tau/16)*.023,.46+math.cos(i*math.tau/16)*.023) for i in range(17)]
        s.pipe(pts,.004,'7e8588',n=6)
        for y,z,x in [(-.313,.419,.138),(-.049,.054,.189),(-.131,.181,.178)]:
            s.ball((side*x,y,z),(.009,.019,.019),'d3ac5b',n=12,m=6)
    finish(s,'BitRings',head,iron)
    s=Sculpt()
    for side in [-1,1]:
        s.pipe([(side*.476,1.103,-.024),(side*.493,1.064,-.127),(side*.493,.958,-.129),(side*.492,.954,.053),(side*.483,1.053,.043),(side*.476,1.103,-.024)],.011,'887965',n=8)
    finish(s,'Stirrups',body,iron)
skin();write('horse_natural' if HORSE else 'unicorn_detailed')
