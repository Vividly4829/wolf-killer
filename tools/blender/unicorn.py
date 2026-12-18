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
    loft(s,[(.13,.105,.12,0,.025),(.08,.12,.15,0,.04),(.018,.125,.165,0,.055),(.0,.117,.155,0,.055)],'84858e',n=28,ripple=.006)
    for i in range(13):
        a=-PI*.65+i*PI*1.3/12
        s.pipe([(math.sin(a)*.107,.125,.025-math.cos(a)*.123),(math.sin(a)*.125,.025,.055-math.cos(a)*.162)],.0014,'c5c3b9',n=4)
    loft(s,[(.127,.109,.123,0,.025),(.144,.10,.113,0,.022)],'b5b1a8',n=28)
    finish(s,'Hoof_'+code,joint,COAT)

def leg(root,code,front,side):
    # Scapula/stifle, carpus/hock and pastern occupy distinct anatomical pivots.
    hip=(side*.31,1.38,.64) if front else (side*.33,1.36,-.73)
    upper=empty('UpperLeg_'+code,hip,root);s=Sculpt()
    rows=[(0,.14,.18),(-.18,.15,.17),(-.39,.097,.10,0,-.035 if front else .12),(-.60,.072,.085,0,-.055 if front else .24)]
    loft(s,catmull([(*r,0,0)[:5] for r in rows],4),'e4e2db',n=24,ripple=.008)
    s.ball((0,-.57,-.055 if front else .24),(.082,.105,.095),'d9d7d0',n=20,m=10)
    finish(s,'UpperAnatomy_'+code,upper,COAT)
    lower=empty('LowerLeg_'+code,(0,-.60,-.055 if front else .24),upper);s=Sculpt()
    loft(s,catmull([(0,.075,.08,0,0),(-.14,.058,.065,0,.01 if front else -.055),(-.57,.047,.052,0,.035 if front else -.12),(-.78,.061,.066,0,.07 if front else -.15)],4),'deddd7',n=20,ripple=.006)
    for side_vein in [-1,1]:s.pipe([(side_vein*.034,-.05,-.046),(side_vein*.032,-.28,-.019),(side_vein*.037,-.68,.02)],[.008,.006,.004],'cccac4',n=6)
    finish(s,'Tendons_'+code,lower,COAT)
    paw=empty('Paw_'+code,(0,-.78,.07 if front else -.15),lower);hoof(paw,code)

def ribbon(s,points,width,color,width_axis=(1,0,0)):
    rows=[];backs=[];points=[Vector(p) for p in points]
    for i,p in enumerate(points):
        t=i/(len(points)-1);w=width*(1-t*.65)*(math.sin(PI*min(.5,t*2))*.45+.55)
        if i==len(points)-1:w=.0008
        tangent=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
        side=Vector(width_axis);side=(side-tangent*side.dot(tangent)).normalized();normal=tangent.cross(side).normalized()
        row=[];back=[]
        for j in range(5):
            k=(j-2)/2;shade=.86+.14*(1-abs(k))+.025*math.sin(i*2.1+j)
            paint=tuple(v*shade for v in color[:3])+(1,);point=p+side*w*k+normal*.003*(1-k*k)
            row.append(s.point(point,paint,0));back.append(s.point(point-normal*.002,paint,0))
        rows.append(row);backs.append(back)
    for i in range(len(rows)-1):
        for j in range(4):
            s.faces.append((rows[i][j],rows[i+1][j],rows[i+1][j+1],rows[i][j+1]))
            s.faces.append((backs[i][j],backs[i][j+1],backs[i+1][j+1],backs[i+1][j]))
        for j in [0,4]:s.faces.append((rows[i][j],backs[i][j],backs[i+1][j],rows[i+1][j]))
    for i in [0,len(rows)-1]:
        for j in range(4):s.faces.append((rows[i][j],rows[i][j+1],backs[i][j+1],backs[i][j]))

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
        if not kind:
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
    mod=flesh.modifiers.new('Continuous anatomical sculpture','REMESH');mod.mode='VOXEL';mod.voxel_size=.018;mod.use_smooth_shade=True;bpy.ops.object.modifier_apply(modifier=mod.name)
    smooth=flesh.modifiers.new('Soft anatomical transitions','SMOOTH');smooth.factor=.7;smooth.iterations=4;bpy.ops.object.modifier_apply(modifier=smooth.name)
    # Cut actual lateral breathing cavities into the sculpted muzzle.
    for side in [-1,1]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=12,location=positions['Head']+Vector(axis((side*.137,-.283,.614))))
        cutter=bpy.context.object;cutter.scale=(.033,.047,.033)
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        bpy.context.view_layer.objects.active=flesh
        carve=flesh.modifiers.new('Recessed nostril','BOOLEAN');carve.operation='DIFFERENCE';carve.solver='EXACT';carve.object=cutter
        bpy.ops.object.modifier_apply(modifier=carve.name);bpy.data.objects.remove(cutter,do_unlink=True)
    reduce=flesh.modifiers.new('Silhouette preserving game topology','DECIMATE');reduce.ratio=.40;reduce.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=reduce.name)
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
        paint.data[v.index].color_srgb=color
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
surface(s,[(-1.16,.035,.05,1.31),(-1.0,.28,.32,1.36),(-.78,.48,.47,1.37),(-.42,.47,.49,1.36),(-.02,.43,.48,1.40),(.29,.43,.47,1.45),(.56,.35,.43,1.48),(.78,.22,.31,1.48)])
# Visible shoulder planes blend into the torso without round-ball limbs.
for side in [-1,1]:
    s.pipe([(side*.29,1.72,.50),(side*.38,1.55,.63),(side*.32,1.30,.66)],[.07,.09,.07],'e1dfd8',n=14)
finish(s,'ThoraxAndHaunches',body,COAT)
neck=empty('Neck',(0,1.46,.61),body);s=Sculpt()
loft(s,catmull([(0,.32,.33,0,0),(.20,.30,.31,0,.09),(.42,.255,.28,0,.21),(.65,.19,.23,0,.30),(.86,.14,.17,0,.31)],4),'e7e5de',n=32,ripple=.008)
for side in [-1,1]:s.pipe([(side*.18,.13,.20),(side*.17,.36,.37),(side*.12,.60,.44)],[.014,.011,.007],'dad8d0',n=8)
finish(s,'ArchedNeck',neck,COAT)
head=empty('Head',(0,.80,.32),neck);s=Sculpt()
surface(s,[(-.17,.055,.10,.015),(-.08,.15,.22,0),(.08,.17,.23,-.035),(.26,.14,.17,-.13),(.46,.115,.12,-.24),(.61,.135,.095,-.30),(.70,.11,.06,-.31)],n=32)
s.ball((0,-.30,.64),(.14,.095,.10),'b9b5b2',n=26,m=14)
s.ball((0,-.375,.51),(.11,.048,.145),'d9d4cd',n=24,m=12)
for side in [-1,1]:
    s.ball((side*.125,-.12,-.005),(.084,.136,.12),'e1ded5',n=24,m=12)
    s.pipe([(side*.145,-.17,.07),(side*.131,-.255,.26),(side*.10,-.32,.43)],[.014,.011,.007],'d2cec5',n=8)
    s.ball((side*.135,-.283,.612),(.008,.035,.043),'45444a',n=18,m=10)
    s.pipe([(side*.139,-.246,.583),(side*.145,-.241,.612),(side*.139,-.260,.651)],.006,'aaa4a1',n=8)
    s.pipe([(side*.13,-.33,.67),(side*.115,-.37,.48),(side*.13,-.26,.28)],.004,'7b7775',n=7)
    s.ball((side*.158,.032,.105),(.026,.025,.034),'b8b4ac',n=18,m=10)
    s.pipe([(side*.16,.057,.068),(side*.177,.066,.104),(side*.165,.051,.143)],.006,'bab6af',n=7)
finish(s,'FaceAndMuzzle',head,COAT)
for side in [-1,1]:
    s=Sculpt();s.ball((side*.187,.035,.109),(.017,.021,.028),'131c22',n=22,m=12);finish(s,'LivingEye',head,EYE)
    ear=empty('Ear_L' if side<0 else 'Ear_R',(side*.11,.17,-.055),head);s=Sculpt()
    leaf(s,(0,0,0),(side*.055,.23,-.045),.052,'dedbd4',.018,n=12)
    leaf(s,(0,.035,.009),(side*.045,.205,-.028),.030,'bca6a0',.020,n=12);finish(s,'EarShell',ear,COAT)
s=Sculpt();loft(s,[(i*.026,.066*(1-i/23)**.8, .066*(1-i/23)**.8,0,.13+i*.010) for i in range(24)],'e4ddb9',n=28)
pts=[];radii=[]
for i in range(125):
    t=i/124;a=t*math.tau*3.4;r=.068*(1-t)**.8;pts.append((math.cos(a)*r,t*.598,.13+t*.23+math.sin(a)*r));radii.append(.010*(1-t)+.001)
s.pipe(pts,radii,'d2bc76',n=7);horn=empty('Horn',(0,.16,.02),head);finish(s,'SpiraledIvoryHorn',horn,HORN)
for side,letter in [(-1,'L'),(1,'R')]:
    leg(body,letter+'F',True,side);leg(body,letter+'R',False,side)
empty('Mane1',(.14,.48,.02),neck);empty('Mane2',(.30,.22,-.13),bpy.data.objects['Mane1'])
s=Sculpt()
for side in [-1,1]:
    for strand in range(120):
        along=strand/119;root_y=.04+along*.83;root_z=-.24+along*.39
        color=colorsys.hsv_to_rgb((.78-along*.84)%1,.64,.89)
        points=[];layer=(strand%3)/2
        for step in range(15):
            t=step/14
            sweep=(.37+.08*math.sin(along*8)+layer*.055)*math.sin(t*PI*.60)
            points.append((side*(.025+layer*.026+sweep),root_y-t*(.58+.14*math.sin(along*5))+.035*math.sin(t*7+along*11),root_z-t*(.20+layer*.10)+.045*math.sin(t*5+along*9)))
        ribbon(s,points,.027+R.random()*.008,color,(0,0,1))
finish(s,'CombedRainbowMane',neck,HAIR)
tail=empty('Tail',(0,1.42,-1.05),body);empty('Tail1',(0,-.32,-.32),tail);empty('Tail2',(0,-.40,-.15),bpy.data.objects['Tail1']);empty('Tail3',(0,-.37,-.07),bpy.data.objects['Tail2'])
s=Sculpt()
for strand in range(145):
    along=strand/144;color=colorsys.hsv_to_rgb((along*.86+.02)%1,.65,.88);a=along*math.tau
    points=[];length=1.28+R.random()*.17
    for step in range(17):
        t=step/16
        width=.055+.19*math.sin(t*PI*.78)
        points.append((math.sin(a)*width+.065*math.sin(t*5+along*6),-t*length,math.cos(a)*width-.04-t*.65+.10*math.sin(t*PI*1.1)))
    ribbon(s,points,.018+R.random()*.009,color,(math.cos(a),0,-math.sin(a)))
finish(s,'SilkenTail',tail,HAIR)
s=Sculpt()
for strand in range(25):
    a=strand/24;points=[]
    for step in range(10):
        t=step/9;points.append(((a-.5)*.15+t*.06,.16-t*.27,.01+t*.14+.025*math.sin(t*4+a*3)))
    ribbon(s,points,.012,colorsys.hsv_to_rgb(.62+a*.18,.58,.83),(1,0,0))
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
            base=(.115,.091,.079) if hair else (.23,.19,.165)
            vertex.color_srgb=tuple(c*value for c in base)+(1,)
    # Fitted raised pommel/cantle, saddle flaps, girth and fine bridling.
    leather=pbr('Saddle leather','241b16',0,.8)
    leather.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.035,.022,.016,1)
    iron=pbr('Bridle iron','383d42',.8,.4)
    iron.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.12,.14,.16,1)
    s=Sculpt()
    surface(s,[(-.43,.29,.035,1.83),(-.34,.34,.045,1.84),(-.12,.33,.035,1.86),(.10,.31,.04,1.87),(.23,.28,.06,1.88)],'281c16',n=28)
    for z in [-.38,.19]:
        s.pipe([(-.30,1.85,z),(-.19,1.99,z),(0,2.035,z),(.19,1.99,z),(.30,1.85,z)],[.045,.05,.05,.05,.045],'302219',n=10)
    for side in [-1,1]:
        leaf(s,(side*.27,1.85,.05),(side*.47,1.31,-.05),.16,'302219',.018,n=14)
        s.pipe([(side*.31,1.78,.04),(side*.46,1.48,.04),(side*.39,1.06,.04)],.028,'302219',n=8)
    finish(s,'FittedSaddle',body,leather)
    s=Sculpt()
    for side in [-1,1]:
        s.pipe([(side*.13,.12,-.10),(side*.18,.035,.10),(side*.14,-.20,.46),(side*.13,-.31,.53)],.012,'281c16',n=8)
        s.pipe([(side*.13,-.31,.53),(side*.32,-.35,.01),(side*.38,-.38,-.43)],.006,'281c16',n=7)
    s.pipe([(-.13,-.23,.54),(0,-.18,.55),(.13,-.23,.54)],.013,'281c16',n=8)
    finish(s,'FittedBridle',head,leather)
    s=Sculpt()
    for side in [-1,1]:
        pts=[(side*.14,-.30+math.sin(i*math.tau/16)*.023,.53+math.cos(i*math.tau/16)*.023) for i in range(17)]
        s.pipe(pts,.004,'7e8588',n=6)
    finish(s,'BitRings',head,iron)
skin();write('horse_natural' if HORSE else 'unicorn_detailed')
