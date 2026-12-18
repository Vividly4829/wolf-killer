"""Articulated horse, compact skinned reindeer, and layered flying crow."""
from pathlib import Path
import sys, math
sys.path.insert(0,str(Path(__file__).resolve().parent))
import bpy
from mathutils import Vector
from wildlife import reset,hull,finish,leaf,eyes,ear,limb,feather
from sculpt import Sculpt,empty,axis,write,tint

def equine(reindeer=False):
    reset();root=empty('Creature');body=empty('Spine',(0,0,0),root)
    coat='725b44' if reindeer else '272930';pale='c8bca5' if reindeer else '35343a'
    # Large horse proportions; the complete reindeer is scaled before skinning.
    s=Sculpt()
    hull(s,[(-1.02,.05,.07,1.10),(-.86,.32,.37,1.11),(-.52,.43,.45,1.12),(-.03,.40,.43,1.15),(.40,.39,.49,1.21),(.68,.30,.38,1.25)],coat,32,750,.021)
    finish(s,'EquineRibcage',body)
    neck=empty('Neck',(0,1.22,.55),body);s=Sculpt()
    s.loft([(0,.27,.28),(.23,.25,.25,0,.11),(.46,.19,.21,0,.24),(.68,.16,.19,0,.34)],pale if reindeer else coat,n=24,ripple=.018)
    # Fine crest strands follow the neck; no floating spikes or emitter nodes.
    for i in range(24):
        t=i/24;s.pipe([(0,.09+t*.57,-.18+t*.28),(.015,.04+t*.57,-.26+t*.28),(.014,-.08+t*.57,-.25+t*.28)],[.019,.021,.002],'252124' if not reindeer else 'ad9c82',n=5)
    if reindeer:
        # A pale throat bib with long hanging guard hairs under the chin.
        for i in range(240):
            a=i*2.39996; t=(i%29)/29
            x=.21*math.sin(a)*(1-.26*t)
            z=.24*math.cos(a)*(1-.17*t)+.34*t
            y=.14+.48*t
            leaf(s,(x,y,z),(x*1.19,y-.13-.05*math.sin(i),z+.036),.016,
                 ['e5dcc2','aea08a','cbbc9f'][i%3],.004,n=4,normal=(math.sin(a),0,math.cos(a)))
    finish(s,'CrestAndNeck',neck)
    head=empty('Head',(0,.63,.36),neck);s=Sculpt()
    hull(s,[(-.17,.06,.10,0),(-.08,.18,.26,0),(.11,.19,.24,-.035),(.36,.15,.16,-.15),(.56,.14,.10,-.23),(.66,.11,.075,-.24)],coat,28,250,.015)
    s.ball((0,-.24,.63),(.15,.11,.11),'483e39' if reindeer else '1c1e22',n=20,m=10)
    for side in [-1,1]:
        s.ball((side*.10,-.195,.68),(.033,.021,.018),'15191b',n=12,m=7)
        s.pipe([(side*.13,-.30,.61),(side*.11,-.33,.49),(side*.12,-.25,.22)],.005,'1a1c20',n=6)
    for side in [-1,1]:
        s.ball((side*.084,-.221,.717),(.032,.026,.015),'191917',n=12,m=6)
        s.pipe([(side*.124,-.29,.652),(side*.145,-.28,.51),(side*.137,-.226,.37)],[.005,.008,.002],'2b231b',n=6)
        for i in range(8):
            s.pipe([(side*.142,-.231+i*.005,.52+i*.011),(side*.202,-.262+i*.007,.57+i*.011)],[.0016,.0002],'cfcabc',n=4)
    eyes(s,.167,.055,.15,.027,'9a311c' if not reindeer else '513722')
    if reindeer:
        for side in [-1,1]:
            s.pipe([(side*.13,.17,-.02),(side*.25,.44,-.08),(side*.37,.72,-.13),(side*.42,.92,-.05)],[.035,.029,.018,.003],'d5c5a4',n=9)
            for i in range(4):
                p=Vector((side*(.20+i*.055),.30+i*.14,-.05-i*.021))
                s.pipe([p,p+Vector((side*.17,.11,.05)),p+Vector((side*.22,.20,.08))],[.020,.012,.001],'c4b393',n=7)
            # A brow tine points forwards, characteristic of reindeer antlers.
            s.pipe([(side*.19,.29,-.02),(side*.20,.33,.24),(side*.16,.45,.34)],[.027,.017,.002],'c7b798',n=8)
    else:
        for side in [-1,1]:
            s.pipe([(side*.19,.08,-.02),(side*.20,-.10,.34),(side*.15,-.24,.65)],.017,'5b4030',n=7)
        s.pipe([(-.14,-.22,.61),(0,-.14,.67),(.14,-.22,.61)],.023,'5c4332',n=7)
    finish(s,'EquineFace',head)
    for side,letter in [(-1,'L'),(1,'R')]:
        ear(head,'Ear_'+letter,(side*.13,.17,-.02),.27 if not reindeer else .21,.063 if not reindeer else .10,coat,'9b837b',side*.05)
        for front,z in [(True,.57),(False,-.66)]:
            limb(root,letter+('F' if front else 'R'),(side*.29,.98,z),.44,.40,.115,coat,(.12,.08,.17),hoof=True)
    tail=empty('Tail',(0,1.22,-.93),body);s=Sculpt()
    if reindeer:s.ball((0,-.08,-.08),(.13,.16,.12),pale,n=14,m=8)
    else:
        for strand in range(25):
            a=strand*math.tau/25;x=math.sin(a)*.07
            s.pipe([(x,0,-.02),(x*1.3,-.27,-.22),(x*1.4,-.58,-.30),(x*.5,-.84,-.25)],[.025,.026,.021,.001],'17191e',n=5)
    finish(s,'TailHair',tail)
    if not reindeer:
        s=Sculpt();hull(s,[(-.48,.28,.03,1.56),(-.35,.44,.055,1.58),(.24,.43,.045,1.58),(.40,.31,.055,1.61)],'5a302b',22)
        for side in [-1,1]:
            s.pipe([(side*.30,1.62,-.25),(side*.47,1.34,-.17),(side*.50,1.00,-.10)],.035,'5b3b29',n=7)
            s.pipe([(side*.50,1.06,-.16),(side*.51,.83,-.16),(side*.51,.83,.04),(side*.50,1.06,.04)],.018,'898b90',n=8)
        finish(s,'FittedSaddle',body);write('horse_detailed')
    else:
        # 4 deer in every Santa: a single shared GPU skin per deer, with real
        # upper/lower leg bones, costs less than the old 5-mesh rigid animal.
        root.scale=(.60,.60,.60)
        compact_skin();write('reindeer_detailed')

def compact_skin():
    bpy.context.view_layer.update()
    pivots=[o for o in bpy.context.scene.objects if o.type=='EMPTY']
    positions={o.name:o.matrix_world.translation.copy() for o in pivots}
    parents={o.name:o.parent.name if o.parent else None for o in pivots}
    arm_data=bpy.data.armatures.new('ReindeerAnatomy');arm=bpy.data.objects.new('ReindeerSkeleton',arm_data);bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm;arm.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
    for name,p in positions.items():
        b=arm_data.edit_bones.new(name);b.head=p;b.tail=p+Vector((0,0,.10))
    for name,parent in parents.items():
        if parent:arm_data.edit_bones[name].parent=arm_data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT');parts=[]
    for obj in list(bpy.context.scene.objects):
        if obj.type!='MESH':continue
        parent=obj.parent.name;matrix=obj.matrix_world.copy();obj.parent=None;obj.matrix_world=matrix
        bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        group=obj.vertex_groups.new(name=parent);group.add(list(range(len(obj.data.vertices))),1,'REPLACE');parts.append(obj)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts:obj.select_set(True)
    bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join();mesh=bpy.context.object;mesh.name='ReindeerSkin'
    mesh.parent=arm;mod=mesh.modifiers.new('Articulated limbs','ARMATURE');mod.object=arm
    for obj in pivots:bpy.data.objects.remove(obj,do_unlink=True)

def crow():
    reset();root=empty('Creature');body=empty('Spine',(0,0,0),root);s=Sculpt()
    hull(s,[(-.38,.025,.035,.28),(-.22,.14,.15,.29),(.01,.18,.18,.31),(.22,.12,.13,.37),(.32,.07,.07,.41)],'222b34',28)
    hull(s,[(.21,.06,.075,.46),(.29,.12,.13,.47),(.38,.11,.105,.46),(.44,.055,.055,.42)],'17202b',24)
    hull(s,[(.40,.056,.04,.425),(.49,.05,.028,.412),(.61,.012,.008,.385)],'313840',18)
    s.pipe([(-.035,.407,.46),(0,.388,.60),(.035,.407,.46)],.003,'090d10',n=5)
    for side in [-1,1]:
        s.ball((side*.098,.50,.355),(.022,.022,.016),'111821',n=14,m=8)
        s.ball((side*.107,.503,.366),(.008,.01,.005),'bed4da',n=10,m=6)
        s.pipe([(side*.064,.20,-.08),(side*.065,.085,.015)],[.014,.012],'363238',n=9)
        for toe in [-1,0,1]:s.pipe([(side*.065,.085,.015),(side*.065+toe*.033,.05,.085),(side*.065+toe*.038,.045,.125)],[.01,.008,.001],'494249',n=7)
    for i in range(9):feather(s,((i-4)*.027,.31,-.23),.36,.025,'26303d' if i%2 else '1b2530',(i-4)*.06)
    for side in [-1,1]:
        for row in range(6):
            a=(row+1)*.18
            for i in range(6):feather(s,(side*.17*math.sin(a),.31+.17*math.cos(a),.16-i*.07),.08,.021,'26323e' if row%2 else '1b2733',side*.05,(side*math.sin(a),math.cos(a),0))
    for side in [-1,1]:
        # Raised orbital rim, nares, throat hackles and scapular coverts.
        s.ball((side*.042,.429,.485),(.008,.005,.016),'090b0e',n=9,m=5)
        for i in range(28):
            a=i*.41
            x=side*(.02+.078*abs(math.sin(a)))
            leaf(s,(x,.42,.37-.025*math.cos(a)),(x*1.26,.29-.04*math.cos(a),.304),.014,'16212b',.003,n=5,normal=(0,0,1))
    finish(s,'CrowAnatomy',body)
    for side,letter in [(-1,'L'),(1,'R')]:
        wing=empty('Wing_'+letter,(side*.13,.36,-.035),body);s=Sculpt()
        s.ball((side*.19,0,-.02),(.22,.035,.14),'202b36',n=20,m=8)
        for i in range(10):
            leaf(s,(side*(.035+i*.032),.012,-.045),(side*(.13+i*.036),-.005,-.28+i*.008),.032,'283644' if i%2 else '1d2a37',.003,n=7,normal=(0,1,0))
        finish(s,'SecondaryFeathers_'+letter,wing)
        tip=empty('WingTip_'+letter,(side*.36,-.005,-.02),wing);s=Sculpt()
        for i in range(9):
            leaf(s,(side*i*.018,0,i*.015),(side*(.24+i*.026),-.012,-.27+i*.058),.034,'2b3846' if i%2 else '1c2836',.004,n=9,normal=(0,1,0))
            start=(side*i*.018,0,i*.015)
            end=(side*(.24+i*.026),-.012,-.27+i*.058)
            s.pipe([Vector(start)+Vector((0,.004,0)),Vector(end)+Vector((0,.003,0))],[.0026,.0005],'44505b',n=4)
        for j in range(2):
            for i in range(12):
                u=i/11
                leaf(s,(side*.03,.011,.12*u),(side*(.145+.093*j+.14*u),.006+j*.006,-.16+.34*u),.024,'263547' if j else '344458',.003,n=5,normal=(0,1,0))
        finish(s,'PrimaryFeathers_'+letter,tip)
    write('crow_detailed')

def werewolf():
    reset();root=empty('Creature');body=empty('Spine',(0,0,0),root);s=Sculpt();coat='44404b';pale='72636d'
    hull(s,[(-.76,.03,.04,.62),(-.62,.22,.26,.61),(-.31,.30,.32,.63),(.02,.34,.36,.67),(.25,.39,.39,.76),(.44,.26,.25,.78)],coat,32,1800,.042)
    # Layered coarse mane follows the back and shoulders.
    for side in [-1,1]:
        for i in range(17):
            z=.32-i*.055;y=.99-i*.013;x=side*(.20+.06*math.sin(i*.8))
            leaf(s,(x,y,z),(x+side*.10,y-.12,z-.14),.032,'5a5260' if i%2 else '35303d',.014,n=6,normal=(side,.6,0))
    finish(s,'BeastCoat',body)
    head=empty('Head',(0,.85,.48),body);s=Sculpt()
    hull(s,[(-.22,.05,.075,.015),(-.12,.22,.24,.035),(.07,.235,.23,.025),(.23,.16,.12,-.05),(.45,.125,.08,-.07),(.55,.10,.055,-.07)],coat,30,700,.027)
    s.ball((0,-.055,.54),(.125,.075,.05),'17151b',n=20,m=10)
    for side in [-1,1]:
        s.ball((side*.055,-.045,.575),(.025,.015,.01),'090a0c',n=12,m=6)
        s.pipe([(side*.12,-.10,.48),(side*.17,-.10,.30),(side*.20,-.05,.17)],.007,'1d1822',n=6)
        s.pipe([(side*.11,.15,.28),(side*.22,.18,.16)],[.035,.029],'342d3c',n=9)
        for i in range(8):
            z=.12+i*.05;s.pipe([(side*.12,-.15,z),(side*.12,-.20-(.045 if i==5 else 0),z+.004)],[.014,.001],'e4d5bb',n=8)
        # Layered cheek ruff, tapered whiskers and an arched supraorbital ridge.
        for i in range(92):
            u=(i%13)/13; v=i//13/7
            x=side*(.193+.036*math.sin(u*math.pi))
            y=.144-u*.25;z=.165-v*.22
            leaf(s,(x*.87,y,z),(x*1.29,y-.073-u*.047,z-.135),.021,['38343a','716866','50474a'][i%3],.008,n=5,normal=(side,.18,0))
        for i in range(12):
            s.pipe([(side*.117,-.082+i*.004,.35+i*.011),(side*.212,-.109+i*.004,.37+i*.012),(side*.244,-.142+i*.005,.40+i*.011)],[.002,.001,.0002],'c9c0ab',n=4)
        s.pipe([(side*.085,.135,.265),(side*.158,.167,.215),(side*.207,.137,.146)],[.018,.043,.012],'635952',n=10)
    eyes(s,.181,.105,.25,.035,'b18137');finish(s,'BeastFace',head)
    for side,letter in [(-1,'L'),(1,'R')]:ear(head,'Ear_'+letter,(side*.17,.19,-.02),.30,.095,coat,'765d68',side*.06)
    jaw=empty('Jaw',(0,-.18,.18),head);s=Sculpt()
    hull(s,[(-.03,.09,.035,-.01),(.10,.15,.055,-.03),(.26,.13,.04,-.025),(.42,.09,.025,-.02)],pale,24)
    s.ball((0,.012,.22),(.10,.014,.16),'aa3c52',n=20,m=7)
    for side in [-1,1]:
        for i in range(8):s.pipe([(side*.11,.01,.01+i*.049),(side*.11,.05+(.025 if i==5 else 0),.01+i*.049)],[.012,.001],'d9cbb0',n=8)
    finish(s,'BitingJaw',jaw)
    for side,letter in [(-1,'L'),(1,'R')]:
        for front in [True,False]:
            limb(root,letter+('F' if front else 'R'),(side*(.29 if front else .24),.62,.34 if front else -.50),.30,.23,.15 if front else .17,coat,(.135,.065,.18),claws=True)
    tail=empty('Tail',(0,.62,-.63),body);s=Sculpt()
    hull(s,[(-.63,.01,.015,-.17),(-.48,.09,.11,-.14),(-.29,.15,.15,-.10),(-.08,.10,.10,-.035),(.01,.06,.065,0)],coat,24,500,.045)
    finish(s,'BeastTail',tail);write('werewolf_detailed')

if __name__=='__main__':
    equine(True);crow();werewolf()
