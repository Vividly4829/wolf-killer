"""Wool knit, oilskin webbing and a double-pocket canvas day pack."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy, Sculpt, empty, write, sin, cos, pi, tau
import random
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(48291)
wool='ddd9ce'
hat=Sculpt()
hat.loft([(.081,.115,.136,0,.005),(.102,.125,.14,0,.009),(.142,.115,.131,0,.012),
    (.183,.092,.108,.012,.018),(.213,.073,.082,.03,.025),(.234,.059,.053,.052,.032),
    (.244,.035,.029,.067,.032),(.247,.018,.015,.082,.032)],wool,0,32,.09)
hat.pipe([(.042,.204,.026),(.083,.215,.03),(.121,.201,.032),(.15,.175,.033),
          (.169,.131,.028),(.174,.095,.018)], [.044,.038,.034,.029,.021,.014],wool,0,14)
for i in range(42):
    t=i*tau/42
    hat.pipe([(.125*sin(t),.114,.009-.14*cos(t)),(.112*sin(t),.145,.012-.13*cos(t)),
        (.012+.093*sin(t),.18,.018-.109*cos(t)),(.03+.071*sin(t),.21,.024-.083*cos(t))],
        [.002,.0032,.0026,.001],'f2eee5' if i%2 else 'b6ada3',0,5)
hat.finish('Cap')
trim=Sculpt()
trim.loft([(.075,.118,.13),(.087,.127,.143),(.113,.128,.145),(.131,.121,.135)],'e3ddce',0,32,.06)
trim.ball((.175,.078,.02),(.043,.044,.043),'f3eddf',0,14,8)
for i in range(155):
    a=i*2.39996
    x=.119*sin(a); z=-.134*cos(a)
    r=rng.uniform(.008,.016)
    vl=rng.choice(['e7e1d5','e3dfd2','fff6e7','ddd7c8'])
    trim.ball((x,rng.uniform(.08,.122),z),(r,r*1.3,r),vl,0,6,3)
for i in range(48):
    a=i*2.39996
    y=(i+.5)/24-1
    length=(1-y*y)**.5
    trim.ball((.175+.04*length*sin(a),.078+.04*y,.02+.04*length*cos(a)),(.009,.012,.011),'f3efe3',0,6,3)
trim.finish('Shearling')
bag=Sculpt()
leather,hide,edge,canvas,brass='483323','614635','977859','6a664c','ba945b'
def strap(x,y1,y2,z,width,color=hide):
    bag.loft([(y1,width,.006,x,z),(y2,width,.006,x,z)],color,4,10)
    for side in (-1,1):
        px=x+side*width*.77
        bag.pipe([(px,y1,z+.004),(px,y2,z+.004)],.0016,edge,4,4)
bag.loft([(.096,.123,.06,0,.184),(.121,.20,.096,0,.19),(.202,.217,.11,0,.195),
          (.438,.213,.116,0,.207),(.512,.202,.11,0,.213),(.566,.157,.071,0,.201)],
         canvas,0,28,.067)
bag.loft([(.421,.201,.121,0,.206),(.44,.222,.131,0,.208),(.507,.217,.124,0,.209),
          (.589,.189,.111,0,.202),(.603,.142,.072,0,.208)],'55533e',0,24,.075)
bag.pipe([(-.068,.575,.19),(-.052,.641,.193),(0,.659,.193),(.052,.641,.193),(.068,.575,.19)],.013,leather,4,8)
for side in [-1,1]:
    x=side*.09
    bag.loft([(.142,.058,.024,x,.293),(.16,.081,.034,x,.30),(.317,.083,.038,x,.302),
        (.346,.068,.029,x,.294)],'4f503d',0,14,.06)
    bag.loft([(.287,.077,.037,x,.31),(.301,.087,.041,x,.307),(.356,.081,.035,x,.308)],canvas,0,14,.05)
    strap(x,.221,.331,.348,.015)
    strap(x,.385,.571,.332,.022)
    for y,z in [(.25,.356),(.415,.34)]:
        bag.pipe([(x-.026,y,z),(x+.026,y,z),(x+.026,y+.024,z),(x-.026,y+.024,z),(x-.026,y,z)],.0035,brass,3,6)
    # Straps over the deltoids; twin seams and leather length adjusters.
    strand=[(.173,.095,-.122),(.178,.214,-.103),(.176,.32,-.127),(.175,.445,-.139),
            (.17,.552,-.122),(.164,.61,-.084),(.159,.638,-.015),(.158,.62,.086),(.144,.546,.185)]
    strap_rows=[]
    for px,h,z in strand:
        x=side*px
        strap_rows.append([bag.point(pt,tuple(int(hide[k:k+2],16)/255 for k in (0,2,4))+(1,),4) for pt in [(x-.027,h,z-.004),(x+.027,h,z-.004),(x+.027,h,z+.004),(x-.027,h,z+.004)]])
    bag.skin(strap_rows)
    for edge_side in [-1,1]:
        bag.pipe([(side*px+edge_side*.022,h,z-.005) for px,h,z in strand],.0014,edge,4,4)
    for h,z in [(.255,-.125),(.457,-.147)]:
        bag.pipe([(side*.146,h,z-.022),(side*.207,h,z+.012),(side*.207,h+.035,z+.012),
            (side*.146,h+.035,z-.022),(side*.146,h,z-.022)],.005,'8a7a55',3,7)
    # Rounded utility pouches, closed flaps and brass press studs.
    x=side*.183
    bag.loft([(.006,.046,.032,x,-.127),(.013,.063,.046,x,-.133),
        (.104,.069,.049,x,-.139),(.13,.064,.044,x,-.136)],leather,4,14,.04)
    bag.loft([(.076,.06,.044,x,-.146),(.13,.07,.051,x,-.138)],hide,4,16,.045)
    bag.ball((x,.091,-.193),(.009,.01,.005),brass,3,8,4)
bag.finish('Daypack')
write('wardrobe')
