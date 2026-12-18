"""Timber architecture, historic fittings and holiday ornaments. Blender 5.2.
Input points are in Godot metres. UV.x is a material class (0 to 7).
The runtime instances common profiles and uses world-space photographic maps.
"""
import math, random, sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy, Sculpt, empty, write, sin, cos, pi, tau, tint, Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(92111)
root=empty('Maritime')
brass='b3935a'
iron='575957'
bronze='695845'
timber='936439'
white='ffffff'
s=Sculpt()
def done(name):
    global s
    item=s.finish(name,root)
    s=Sculpt()
    return item
def beam(p,d,paint=white,kind=1,edge=.008):
    x,y,z=p
    w,h,l=[a*.5 for a in d]
    q=min(edge,min(w,h,l)*.48)
    outline=[(-w+q,-l),(-w,-l+q),(-w,l-q),(-w+q,l),(w-q,l),(w,l-q),(w,-l+q),(w-q,-l)]
    rows=[]
    for v,f,c in [(-h,q,.73),(-h+q,0,.94),(h-q,0,1),(h,q,.96)]:
        rows.append([s.point((x+a*(w-f)/w,y+v,z+b*(l-f)/l),tint(paint,c),kind) for a,b in reversed(outline)])
    s.skin(rows)
def nail(p,r=.011,axis=(0,1,0)):
    v=Vector(axis)*r
    s.pipe([Vector(p)-v*.32,Vector(p)+v*.23,Vector(p)+v*.43],[r,r,.75*r],iron,3,6)
def arc(center,r,wire,col,kind=3,n=20,plane='xz'):
    x,y,z=center
    s.pipe([(x+sin(a)*r,y+(r*cos(a) if plane=='xy' else 0),z+(r*cos(a) if plane=='xz' else 0)) for a in [i*tau/n for i in range(n+1)]],wire,col,kind,6)
def petal(base,tip,width,col,side,weight=1):
    a=Vector(base); b=Vector(tip); t=Vector(side)*width
    mid=a.lerp(b,.49)
    q=[s.point(p,tint(col,k*weight),5) for p,k in [(a,.58),(mid+t,.92),(mid+Vector((0,width*.38,0)),1.0),(mid-t,.78),(b,1.04)]]
    s.faces.extend([(q[0],q[2],q[1]),(q[2],q[4],q[1]),(q[0],q[3],q[2]),(q[2],q[3],q[4])])

beam((0,0,0),(1,1,1),edge=.039)
done('OakBeam')
beam((0,0,0),(1,1,1),kind=2,edge=.018)
done('LapBoard')
beam((0,0,0),(1,1,1),'b1a18d',edge=.021)
for side in [-1,1]:
    for z in [-.28,.28]:
        s.loft([(.497,.003,.04,.395*side,z),(.517,.003,.04,.395*side,z)],iron,3,6)
done('BridgeBoard')
beam((0,-.04,0),(.93,.92,.93),'a5907c',edge=.075)
for y in [.32,.376,-.18]:
    beam((0,y,0),(.974,.024,.974),iron,3,.01)
    for side in [-1,1]:
        s.ball((side*.488,y,0),(.047,.007,.06),brass,3,6,3)
s.loft([(.412,.684,.684),(.441,.669,.669),(.489,.065,.065)],'7c7161',3,4)
done('BridgePost')
s.loft([(-.5,.424,.424),(-.493,.482,.482),(.423,.486,.485),(.47,.496,.49),(.5,.443,.443)],'978372',1,10,.04)
for y in [.45,.465,.399]:
    arc((0,y,0),.493,.019,iron,3,10)
done('Pile')
# Enamel quay drum, rolled rims, fluting, threaded plug, two recessed caps.
s.loft([(-.43,.273,.273),(-.424,.296,.296),(-.399,.289,.289),(-.257,.29,.29),(-.241,.3,.3),(-.228,.29,.29),(.229,.29,.29),(.241,.3,.3),(.254,.289,.289),(.397,.289,.289),(.413,.292,.292),(.43,.277,.277),(.421,.266,.266)],'316080',4,40,.009)
for y in [-.413,.42]:arc((0,y,0),.291,.011,'756a54',3,40)
for y in [-.118,.163]:arc((0,y,0),.29,.007,'cda461',4,40)
for x,r in [(-.19,.029),(.19,.043)]:
    arc((x,.426,0),r,.004,iron,3,16)
    s.loft([(.42,r,r,x,0),(.444,r*.84,r*.84,x,0)],'635b46',3,8)
done('QuayDrum')
# Life ring with four cloth straps, rope attachment eyes and an external grab line.
for j in range(48):
    a,b=tau*j/48,tau*(j+1)/48
    c='efe1bb' if j%12<3 else 'c14429'
    s.pipe([(.258*cos(t),.258*sin(t),0) for t in [a-.002,b+.002]],.0645 if j%12<3 else .062,c,5,12)
    if j%12==1:
        s.pipe([(.314*cos(a),.314*sin(a),0),(.36*cos(a),.36*sin(a),0)],.012,iron,3)
arc((0,0,0),.356,.009,'dbc193',5,48,'xy')
done('Lifering')
# Timber sash, glazing putty, sill, rain cap and cast corner catches.
beam((0,0,0),(1,1,.033),'49616a',6)
for i in [-.5,0,.5]:
    beam((i,0,.034),(.05,1.09,.065),'cbc9b3',2)
    beam((0,i,.041),(1.08,.04,.055),'cbc9b3',2)
    for t in [-1,1]:beam((i+t*.026,0,.052),(.007,1,.014),'968c75',2,.002)
beam((0,-.542,.069),(1.148,.063,.197),'d7cdb9',2)
beam((0,.551,.063),(1.124,.037,.19),'676961',3)
for x in [-.477,.477]:
    for y in [-.431,.431]:
        beam((x,y,.075),(.059,.068,.012),bronze,3)
        nail((x,y,.083),.009,(0,0,1))
done('Sash')
# Wall-mounted apothecary case. Fixed world dimensions protect the gun pivots.
for i in range(9):beam(((i-4)*.144,0,0),(.142,.973,.057),'544137')
for x in [-.65,.65]:beam((x,0,.009),(.066,1.05,.101),'4c3628')
for y in [-.49,.49]:beam((0,y,.016),(1.35,.079,.099),'694c34')
for x in [-.581,.581]:
    for y in [-.467,.467]:
        beam((x,y,.068),(.125,.064,.009),brass,3)
        for dx in [-.037,.037]:nail((x+dx,y,.075),.008,(0,0,1))
for x in [-.34,.34]:
    for y in [-.297,.114]:
        s.pipe([(x,y+.098,.043),(x,y,.055),(x,y-.023,.093),(x,y-.016,.168),(x,y+.02,.178)],.012,'ab8857',3,10)
done('Cabinet')
beam((0,0,0),(1.35,.078,.452),'88603e')
for x in [-.484,.484]:
    beam((x,-.154,-.168),(.07,.267,.063),'876347')
    s.pipe([(x,-.26,-.157),(x,-.085,.039),(x,-.04,.148)],.024,iron,3)
    for z in [-.177,.164]:nail((x,.04,z))
done('SupplyShelf')
beam((0,0,0),(1.35,.30,.08),'282e2c')
for x in [-.646,.646]: beam((x,0,.039),(.013,.261,.009),brass,3)
for y in [-.13,.13]: beam((0,y,.039),(1.305,.011,.009),brass,3)
for x in [-.612,.612]:
    for y in [-.101,.101]:nail((x,y,.04),.012,(0,0,1))
done('Sign')
for k in range(9):
    beam(((k-4)*.243,0,0),(.241,2.5,.19),'966a45',1,.017)
    for y in [-.937,.872]:nail(((k-4)*.243,y,-.093),.022,(0,0,-1))
for y in [-.954,.873]:beam((0,y,.091),(2.2,.164,.075),'75513a')
beam((0,1.224,.016),(2.25,.08,.313),'575651',3)
done('Backstop')
s.loft([(-.5,.965,.965),(-.19,1,1),(.32,1,1),(.48,.99,.99)],white,5,68,.005)
done('Card')
# Brass cage and two-piece ventilated chimney of a cabin hurricane lantern.
s.loft([(-.241,.109,.109),(-.229,.141,.141),(-.214,.149,.149),(-.169,.145,.145),(-.147,.11,.11),(-.134,.084,.084)],bronze,3,30)
s.loft([(.126,.103,.103),(.14,.161,.161),(.16,.159,.159),(.191,.101,.101),(.214,.068,.068),(.267,.069,.069),(.283,.082,.082),(.291,.043,.043)],brass,3,32)
for i in range(9):
    a=tau*i/9
    s.pipe([(.106*sin(a),-.145,.106*cos(a)),(.148*sin(a),-.077,.148*cos(a)),(.121*sin(a),.132,.121*cos(a))],.0045,brass,3)
    s.ball((.072*sin(a),.241,.072*cos(a)),(.009,.017,.009),'221f19',0,8,4)
for y in [-.105,.052]:arc((0,y,0),.139,.005,bronze,3,28)
s.pipe([(.14*cos(i*pi/20),.189+.181*sin(i*pi/20),0) for i in range(21)],.006,iron,3)
done('Hurricane')
s.loft([(-.15,.063,.063),(-.126,.091,.091),(-.078,.122,.122),(-.03,.124,.124),(.091,.078,.078),(.149,.086,.086)],'ffe1a1',7,32)
done('Glass')
# Detailed holiday sprigs, pleated ribbon, blown glass and creased tinsel star.
s.loft([(-.48,.083,.083),(.47,.029,.029)],'77634a',5,6)
for i in range(27):
    a=i*2.39996
    out=Vector((cos(a),0,sin(a)))
    tangent=Vector((-sin(a),0,cos(a)))
    u=i/27
    p=Vector((0,-.46+.77*u,0))
    q=p+out*(.87*(1-u)+.065)+Vector((0,.13,0))
    petal(p,q,.148*(1-u)+.053,white,tangent,.86+.12*sin(a))
    for side in [-1,1]:
        petal(p.lerp(q,.35),q+side*tangent*.114+Vector((0,.084,0)),.075,'eee6d4',tangent)
done('Fir')
s.ball((0,0,0),(1,.98,1),white,5,12,7)
s.loft([(.898,.228,.228),(1.061,.215,.215)],'e2c897',3,8)
done('Bauble')
s.loft([(-.94,.12,.12),(-.801,.61,.61),(-.52,.89,.89),(-.15,1,1),(.242,.917,.917),(.542,.621,.621),(.739,.32,.32),(.91,.29,.29)],white,7,8)
done('Bulb')
for side in [-1,1]:
    for i in range(10):
        a,b=i*tau/10,(i+1)*tau/10
        v=[(0,0,.295*side)]
        for j,t in [(i,a),(i+1,b)]:
            d=1 if j%2==0 else .443
            v.append((sin(t)*d*side,cos(t)*d,.021*side))
        s.faces.append(tuple(s.point(q,tint('ecb960' if i%2 else 'a86626'),3) for q in v))
        s.pipe(v,.015,'ffdb94',3,5)
done('Star')
s.loft([(-.5,.48,.48),(-.44,.5,.5),(.454,.49,.49),(.5,.436,.436)],white,5,8)
done('Wire')
s.loft([(-.268,.047,.034,.066),(-.247,.094,.041,.068),(-.192,.091,.041,.07),(-.155,.066,.04,.028),(-.112,.064,.04),(-.03,.071,.044),(.009,.079,.041)],white,5,18,.091)
for i in range(4):arc((0,-.026+i*.014,0),.069,.014,'f3e4c7',5,16)
done('Stocking')
beam((0,0,0),(1,1,1),white,5,.044)
done('Trim')
for sign in [-1,1]:
    path=[]
    for i in range(19):
        a=i*tau/18
        path.append((sign*(.13+.39*(1-cos(a))),.3*sin(a)+.16*(1-cos(a)),.14*sin(2*a)))
    s.pipe(path,.126,white,5,8)
    s.pipe([(sign*.04,.056,0),(sign*.26,-.459,.15),(sign*.43,-1.017,.109)],[.12,.15,.09],'e2d5c6',5,9)
s.ball((0,.1,.113),(.265,.247,.256),white,5,12,6)
done('Bow')
# Staggered cedar pickets, coach bolts, iron shoes and a hewn lookout shelter.
# All parts go into one static mesh per tower, independent of the travel trigger.
for side in [-1,1]:
    for wall in [-1,1]:
        x,z=side*1.3,wall*1.3
        beam((x,3.49,z),(.217,8.74,.207),'af8f6e',edge=.024)
        for y in [.48,5.68,7.91]:
            beam((x,y,z),(.235,.127,.227),iron,3)
            nail((x,y,z+wall*.117),.025,(0,0,1))
        beam((x,-.064,z),(.32,.886,.31),'575252',3,.025)
    for i in range(2):
        def xyz(a,b,c):return (c,b,a) if i else (a,b,c)
        def dims(a,b,c):return (c,b,a) if i else (a,b,c)
        for y in [2.82,5.88,7.82]:
            beam(xyz(0,y,side*1.298),dims(2.85,.163,.18),'9c7856')
        for tier in [0,1]:
            for k in [-1,1]:
                s.pipe([xyz(-1.31*k,.087+tier*2.845,side*(1.413+.06*k)),
                        xyz(1.31*k,2.98+tier*2.845,side*(1.413+.06*k))],.075,'8f7657',1,8)
        for j in range(-8,9):
            h=random.uniform(.79,.83)
            beam(xyz(j*.169,6.083+h*.5,1.479*side),dims(.166,h,.056),random.choice(['baa184','b59a75','a69074']))
            for y in [6.18,6.8]:nail(xyz(j*.169,y,1.509*side),.012,xyz(0,0,1))
        for y in [6.15,6.818,6.946]:
            beam(xyz(0,y,1.411*side),dims(3.03,.094,.195),'a78662')
        beam(xyz(0,7.979,side*1.753),dims(3.53,.16,.051),'434948',3)
for i in range(-9,10):
    beam((i*.169,6.019,0),(.167,.116,3.213),'cab598')
for i in range(19):
    beam((0,8.037+i*.035,0),(3.54-i*.18,.083,3.54-i*.18),'67685e',4,.009)
s.loft([(8.715,.152,.152),(8.911,.036,.036)],brass,3,12)
for x in [-.245,.245]:beam((x,2.98,1.579),(.07,6.47,.097),'d1a474')
for j in range(22):
    beam((0,j*.258+.34,1.606),(.52,.067,.083),'c29d74')
    for x in [-.245,.245]:nail((x,j*.258+.34,1.65),.015,(0,0,1))
done('SignalTower')

# Tongue-and-groove supply trunk, leather straps, latch and folding handles.
for j in range(-2,3):
    beam((j*.131,0,0),(.129,.389,.442),'caa072')
    beam((j*.131,.221,0),(.129,.049,.446),'caa37a')
for side in [-1,1]:
    for y in [-.168,.173]:beam((0,y,0),(.669,.044,.452),iron,3)
    x=.206*side
    beam((x,.026,0),(.049,.446,.461),'584436',5)
    for y in [-.147,.13,.226]:nail((x,y,.234),.009,(0,0,1))
    s.pipe([(.336*side,.058,-.078),(.37*side,-.012,-.079),(.37*side,-.021,.079),(.336*side,.058,.078)],.011,brass,3,10)
beam((0,.172,.235),(.069,.126,.02),brass,3)
arc((0,.157,.254),.024,.007,iron,3,12,'xy')
done('Cache')

# Fly agaric. Varied convex caps with rolled lips, pendant skirts, gills and
# irregular pale remnants of the veil following the dome of each individual.
for x,z,h,r in [(-.188,0,.191,.113),(.052,.071,.271,.161),(.251,-.072,.149,.092)]:
    def stalk(level):return x+.024*level,z+.035*sin(level*1.7)
    s.loft([(h*t,w*r,w*r,*stalk(t)) for t,w in [(-.1,.41),(.12,.36),(.21,.26),(.57,.195),(.59,.39),(.62,.38),(.72,.188),(.98,.154)]],'e4d1ac',5,16,.09)
    cx,cz=stalk(1)
    s.loft([(h-.013,r*.285,r*.285,cx,cz),(h-.002,r*.982,r*.982,cx,cz)],'d1be9c',5,24,.046)
    for i in range(26):
        a=i*tau/26
        s.pipe([(cx+r*w*cos(a),h-.014+w*.011,cz+r*w*sin(a)) for w in [.17,.96]],.0025,'f9ecd0',5,4)
    s.loft([(h+r*.59*sin(t),r*cos(t),r*cos(t),cx,cz) for t in [-.02,.11,.31,.62,.97,1.21,1.542]],'af3c1a',5,28,.045,
           lambda p,a,j:(p,.83+.22*abs(sin(a*2.3))+.09*cos(j*2.2)))
    for i in range(39):
        a=2.39996*i; u=random.uniform(.08,.948); w=r*random.uniform(.023,.066)
        s.ball((cx+r*u*sin(a),h+r*.586*math.sqrt(1-u*u),cz+r*u*cos(a)),(w,.6*w,w*1.1),'ead6ad',5,6,3)
done('Amanita')

# Game projectiles face -Z. Swept collision remains on the shot path.
s.pipe([(0,0,-.153),(0,0,.19)],.006,'c3a470',1,9)
s.pipe([(0,0,-.21),(0,0,-.16),(0,0,-.144)],[.0008,.014,.008],iron,3,8)
for i in range(3):
    a=i*tau/3
    for j in range(9):
        d=.025*sin((j+1)*pi/11); z=.081+j*.009
        s.pipe([(0,0,z),(d*sin(a),d*cos(a),z+.024)],.0046,'d9cbbb' if i else '853f28',5,4)
for z in [-.145,.078,.177,.19]:s.pipe([(0,0,z-.004),(0,0,z+.004)],.0078,brass,3,9)
done('Bodkin')
s.pipe([(0,0,z) for z in [-.089,-.076,-.031,.052,.069,.077]],[.01,.03,.047,.047,.044,.032],iron,3,16)
for z in [-.031,.043,.057]:s.pipe([(0,0,z),(0,0,z+.007)],.048,brass,3,20)
done('MortarShell')

# Cast-iron stove door, glowing logs, and blackened brass grate.
for side in [-1,1]:
    beam((.159*side,0,.009),(.021,.365,.023),'393733',3)
    beam((0,.173*side,.009),(.337,.019,.024),'393733',3)
    for y in [-.165,.165]:nail((.159*side,y,.025),.007,(0,0,1))
for i in range(3):
    s.pipe([(-.143,-.137+i*.019,.022),(.13,-.144+i*.03,.022)],.019,'473632',1,9)
for i in range(20):
    s.ball((random.uniform(-.128,.128),random.uniform(-.149,-.104),.039),(.011,.004,.003),'db4613',7,6,3)
for i in range(-4,5):
    beam((.032*i,-.12,.047),(.007,.089,.008),'393736',3)
beam((0,-.092,.05),(.322,.008,.008),'504337',3)
done('Stove')
write('harbour')
