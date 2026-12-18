"""Build the articulated hunter and the fitted base for the campaign costumes.
blender --factory-startup -b --python tools/blender/hunter.py
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy, Sculpt, empty, write, sin, cos, pi, tau


bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.fps=30
scene.frame_start=1
scene.frame_end=33
coat,shade,skin,hide,brass,ink,thread='d2d3c9','92958d','ba886c','44332c','bd9560','211f22','bda680'
WOOL,SKIN,METAL,LEATHER=1,2,3,4
root=empty('HunterRig')
joints={}
def joint(name,p,parent):
    j=empty(name,p,parent)
    joints[name]=j
    return j

torso=joint('torso',(0,.84,0),root)
head=joint('head',(0,.77,-.025),torso)
s=Sculpt()
# Pelvis, raised waxed-canvas yoke, shaped collar, wind flap and hand-sewn edges.
s.loft([(-.065,.172,.118),(-.03,.207,.138),(.048,.204,.138),(.107,.189,.124)],'45433e',0,22,.035)
s.loft([(-.022,.226,.157),(-.008,.241,.173),(.032,.239,.168),(.061,.211,.157),
        (.11,.218,.154),(.14,.204,.141),(.175,.211,.152),(.203,.199,.147),
        (.236,.213,.154),(.28,.211,.147),(.38,.228,.163),(.46,.26,.169),
        (.512,.273,.157),(.565,.264,.142),(.594,.248,.132),(.624,.158,.107),(.63,.091,.087)],
       coat,WOOL,32,.05)
s.loft([(.568,.269,.15),(.585,.267,.155),(.61,.194,.13),(.635,.124,.097)],shade,WOOL,26,.025)
s.loft([(.59,.09,.082),(.66,.075,.08),(.72,.076,.076)],'935f4c',SKIN,18)
s.loft([(.568,.135,.131),(.60,.153,.141),(.64,.127,.123),(.67,.119,.115),
        (.683,.115,.11),(.688,.099,.083)],'ddd2b7',WOOL,24,.073)
s.loft([(.041,.232,.169),(.05,.241,.179),(.099,.229,.168),(.107,.222,.16)],hide,LEATHER,28)
for h in (.053,.096):
    s.loft([(h,.24,.179),(h+.003,.24,.179)],'957659',LEATHER,30)
for side in (-1,1):
    s.pipe([(side*.028,y,z) for y,z in [(.106,-.155),(.2,-.149),(.265,-.153),(.39,-.167),(.47,-.17),(.57,-.15)]],.003,shade,WOOL)
    for k in range(7):
        h=.17+k*.05
        s.pipe([(side*.205,h-.015,-.035),(side*.181,h,-.095),(side*.133,h+.009,-.125)],
               [.002,.005,.001],'aaaea2',WOOL)
    # Gathered pocket flaps with a brass rivet and welt.
    x=side*.122
    s.loft([(.282,.042,.020,x,-.133),(.289,.065,.031,x,-.136),(.403,.063,.031,x,-.144),
            (.421,.053,.023,x,-.147)],'b9b8aa',WOOL,12,.03)
    s.pipe([(x-.048,.395,-.163),(x,.374,-.179),(x+.048,.395,-.163)],.006,shade,WOOL)
    s.ball((x,.389,-.179),(.008,.008,.005),brass,METAL,8,4)
for i in range(6):
    h=.134+i*.078
    z=-.146-.022*sin(i*pi/5)
    s.ball((0,h,z-.004),(.014,.014,.009),hide,LEATHER)
    s.ball((0,h,z-.011),(.009,.009,.004),brass,METAL,8,4)
s.pipe([(-.035,.055,-.186),(.036,.055,-.186),(.036,.095,-.186),(-.035,.095,-.186),(-.035,.055,-.186)],.005,brass,METAL,8)
# Piped collar, lapped placket and tightly spaced brass button threads.
for side in [-1,1]:
    for i in range(20):
        h=.137+i*.02
        z=-.155-.019*sin(i*pi/20)
        s.pipe([(side*.024,h,z),(side*.024,h+.011,z-.001)],.0015,thread,0,4)
    for i in range(9):
        h=.256+.043*i
        x=side*(.177+.012*sin(i*.7))
        s.pipe([(x,h,-.121),(x*.96,h+.017,-.124),(x*.92,h+.02,-.127)],[.002,.004,.001],shade,1,4)
    s.pipe([(side*.013,.667,-.116),(side*.089,.649,-.085),(side*.124,.626,-.033)],.003,thread,0,5)
s.finish('Jacket',torso)

import portrait
portrait.build(head)

for side in (-1,1):
    suffix='L' if side<0 else 'R'
    hip=joint('hip'+suffix,(side*.13,.015,0),torso)
    knee=joint('knee'+suffix,(0,-.39,.015),hip)
    shoulder=joint('shoulder'+suffix,(side*.265,.57,0),torso)
    elbow=joint('elbow'+suffix,(side*.035,-.31,0),shoulder)
    s=Sculpt()
    s.loft([(-.426,.054,.054),(-.392,.084,.091),(-.361,.09,.096),
            (-.351,.081,.094),(-.324,.094,.104),(-.286,.088,.101),
            (-.192,.103,.116),(-.08,.119,.115),(.026,.114,.116),(.079,.063,.065)],
            '504c43',0,18,.09)
    s.pipe([(side*x,y,0) for x,y in [(.084,-.38),(.092,-.32),(.104,-.18),(.119,-.09),(.112,.022)]],.004,'776c59')
    s.finish('Breeches'+suffix,hip)
    s=Sculpt()
    s.loft([(-.312,.066,.065),(-.254,.065,.076),(-.203,.079,.082),(-.16,.072,.072),
            (-.111,.079,.085),(-.09,.089,.091),(-.067,.074,.076),(-.039,.087,.089),(.017,.081,.082),(.056,.055,.052)],
            '49463f',0,17,.065)
    s.loft([(-.45,.074,.143,0,-.062),(-.443,.088,.16,0,-.063),(-.413,.089,.162,0,-.065),(-.407,.088,.158,0,-.068)],'1c1b19',0,24)
    s.loft([(-.41,.086,.16,0,-.066),(-.377,.086,.159,0,-.068),(-.348,.081,.14,0,-.055),
            (-.31,.076,.105,0,-.022),(-.276,.069,.080),(-.24,.074,.077),
            (-.205,.077,.084),(-.19,.083,.091),(-.178,.076,.081)],hide,LEATHER,20,.05)
    for i in range(5):
        y=-.211-i*.026
        z=-.081-max(0,i-2)*.019
        s.pipe([(-side*.037,y,z),(0,y-.011,z-.012),(side*.037,y-.021,z-.012)],.003,thread)
        for sign in (-1,1): s.ball((sign*.037,y,z),(.005,.005,.004),brass,METAL,6,3)
    s.finish('LacedBoot'+suffix,knee)
    s=Sculpt()
    s.loft([(-.36,.045,.052,.035*side),(-.322,.081,.08,.035*side),(-.292,.087,.083,.034*side),
            (-.26,.08,.083,.027*side),(-.21,.094,.095,.019*side),(-.12,.103,.107,.009*side),
            (-.045,.108,.116),(.005,.107,.119),(.055,.092,.101),(.091,.061,.061),(.1,.025,.024)],
            coat,WOOL,18,.07)
    s.loft([(-.121,.105,.109,.009*side),(-.103,.106,.112,.009*side)],shade,WOOL,18)
    s.finish('UpperSleeve'+suffix,shoulder)
    s=Sculpt()
    s.loft([(-.266,.053,.057),(-.227,.063,.067),(-.204,.058,.062),(-.173,.071,.078),
            (-.132,.067,.073),(-.056,.084,.083),(-.033,.089,.088),(-.014,.078,.078),(.028,.074,.074)],
            coat,WOOL,18,.09)
    s.loft([(-.289,.056,.061),(-.274,.064,.065),(-.241,.063,.066),(-.235,.058,.058)],hide,LEATHER)
    s.ball((side*.06,-.259,0),(.008,.012,.013),brass,METAL)
    s.ball((0,-.317,-.008),(.045,.066,.057),hide,LEATHER)
    for i in range(4):
        z=-.052+i*.026
        s.pipe([(side*.016,-.321,z),(side*.018,-.363,z),
                (-side*.006,-.383+i*.004,z),(-side*.037,-.362,z)],
               [.017,.017,.015,.011],'382b24',LEATHER,8)
    s.pipe([(-side*.03,-.305,-.043),(-side*.043,-.33,-.062),(-side*.036,-.35,-.021)],[.026,.02,.014],hide,LEATHER,9)
    for i in range(3):
        z=(i-1)*.019
        s.pipe([(side*.042,-.277,z),(side*.048,-.302,z),(side*.043,-.341,z)],.002,'957149',LEATHER,4)
    s.finish('Gloves'+suffix,elbow)

# Keyed stride in Blender. Runtime blends this motion with crouch, jump,
# ladder, riding and special attacks using the same named pivots.
for f,hip,knee,shoulder,elbow in [(0,.43,-.19,-.39,.31),(4,.244,-.27,-.28,.23),
    (8,.04,-.092,-.05,.18),(12,-.206,-.08,.212,.33),(16,-.41,-.21,.403,.424),
    (20,-.19,-.74,.318,.533),(24,.277,-.978,.083,.50),(28,.557,-.592,-.198,.374)]:
    for suffix,shift in [('L',0),('R',16)]:
        frame=(f+shift)%32+1
        for base,value in [('hip',hip),('knee',knee),('shoulder',shoulder),('elbow',elbow)]:
            obj=joints[base+suffix]
            obj.rotation_euler.x=value
            obj.keyframe_insert(data_path='rotation_euler',frame=frame)
            if frame==1: obj.keyframe_insert(data_path='rotation_euler',frame=33)
scene.frame_set(1)
write('hunter',True)
