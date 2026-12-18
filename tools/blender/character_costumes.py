"""Tailored character accessories, all authored and exported inside Blender.

Coordinates and moving-joint origins match FieldCharacter. No gameplay geometry.
"""
import sys, random
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy,Sculpt,empty,write,sin,cos,pi,tau
bpy.ops.wm.read_factory_settings(use_empty=True)
root=empty('CostumeLibrary')
rng=random.Random(8721)
GOLD='ae8d54'; STEEL='8a9293'; DARK='282a29'; LEATHER='4c3529'; IVORY='c9c1a6'
from trimmings import ornament
def finish(s,name):
    ornament(s,name)
    return s.finish(name,root)
def ring(s,y,rx,rz,color,tag=0,t=.004,x=0,z=0,n=32):
    s.pipe([(x+rx*sin(i*tau/n),y,z-rz*cos(i*tau/n)) for i in range(n+1)],t,color,tag,6)
def seam(s,pts,col=IVORY,t=.0015):
    s.pipe(pts,t,col,0,4)
def folded(s,rows,color,tag=1,n=32,amount=.025):
    def sculpt(p,a,j):
        wave=(sin(a*5.0+p[1]*16)+.42*sin(a*11.0-p[1]*19))*amount
        return (p[0]*(1+wave),p[1]+sin(a*7+j)*amount*.025,p[2]*(1+wave)),1+.025*cos(a*4+j)
    s.loft(rows,color,tag,n,edit=sculpt)
def leather_strip(s,points,width=.022,col=LEATHER):
    # Flattened solid ribbon, not a row of cylindrical straps.
    rings=[]
    for x,y,z in points:
        rings.append([s.point(p,tuple(int(col[k:k+2],16)/255 for k in (0,2,4))+(1,),4) for p in [(x-width,y,z-.006),(x+width,y,z-.006),(x+width,y,z+.006),(x-width,y,z+.006)]])
    s.skin(rings)
    for side in [-1,1]: seam(s,[(x+side*width*.78,y,z-.0065) for x,y,z in points],'ad9170')
def buckle(s,x,y,z,w=.025,h=.025):
    s.pipe([(x-w,y-h,z),(x+w,y-h,z),(x+w,y+h,z),(x-w,y+h,z),(x-w,y-h,z)],.003,GOLD,3,6)
    s.pipe([(x,y-h,z),(x,y+h*.5,z)],.0025,GOLD,3,5)

# Curved overlapping lorica bands, rolled edges and individually peened rivets.
s=Sculpt()
for i in range(7):
    y=.11+i*.066; rx=.223+(.02 if i>3 else 0); rz=.18
    s.loft([(y,rx,rz),(y+.006,rx+.005,rz+.004),(y+.054,rx+.002,rz+.002),(y+.058,rx,rz)],STEEL,3,40)
    ring(s,y+.006,rx+.006,rz+.005,'52595a',3,.002)
    for side in [-1,1]:
        s.ball((side*.067,y+.033,-rz-.006),(.006,.006,.003),GOLD,3,8,4)
for side in [-1,1]:
    leather_strip(s,[(side*.12,.15,-.188),(side*.125,.34,-.189),(side*.14,.52,-.19)],.012)
    for y in [.24,.43]:buckle(s,side*.125,y,-.204,.016,.019)
finish(s,'RomanCuirass')
s=Sculpt()
for i in range(4):
    s.loft([(-.045-i*.035,.118+i*.007,.143),(-.015-i*.035,.125+i*.007,.148)],STEEL,3,24)
    ring(s,-.043-i*.035,.12+i*.007,.145,GOLD,3,.002)
finish(s,'RomanPauldron')
s=Sculpt()
s.loft([(.034,.159,.148),(.058,.166,.154),(.13,.153,.145),(.204,.112,.108),(.232,.052,.054),(.236,.008,.01)],STEEL,3,40)
ring(s,.054,.168,.156,GOLD,3,.004)
for side in [-1,1]:
    folded(s,[(-.122,.026,.045,side*.14,-.04),(-.08,.033,.057,side*.15,-.03),(.046,.024,.05,side*.149,-.025)],STEEL,3,12,.012)
    for y in [-.09,-.05]:s.ball((side*.17,y,-.065),(.005,.005,.004),GOLD,3,6,4)
folded(s,[(.019,.165,.06,0,.13),(.04,.18,.075,0,.14),(.053,.165,.071,0,.13)],STEEL,3,30,.01)
finish(s,'RomanHelmet')
s=Sculpt()
folded(s,[(-.27,.125,.162),(-.24,.123,.154),(-.08,.112,.144),(.026,.109,.138)],'742f28',0,28,.06)
for i in range(5):leather_strip(s,[((i-2)*.044,-.01,-.15),((i-2)*.049,-.22,-.178)],.017)
finish(s,'RomanTail')
s=Sculpt()
# Barrel-curved shield with a thick laminated rim and a convex metal boss.
loops=[]
for y in [-.50,-.48,.48,.50]:
    loops.append([s.point((x,y,-.075-.13*(1-(x/.32)**2)),(0.40,.10,.075,1),0) for x in [-.32,-.25,-.16,0,.16,.25,.32]])
for lo,hi in zip(loops,loops[1:]):
    for i in range(6):s.faces.append((lo[i],hi[i],hi[i+1],lo[i+1]))
for side in [-1,1]:
    s.pipe([(side*.32,-.50,-.075),(side*.32,.50,-.075)],.012,GOLD,3,8)
    s.pipe([(x,side*.50,-.075-.13*(1-(x/.32)**2)) for x in [-.32,-.24,-.12,0,.12,.24,.32]],.012,GOLD,3,8)
    for i in range(9):s.ball((side*.30,-.44+i*.11,-.094),(.006,.006,.006),GOLD,3,6,4)
    s.pipe([(side*.04,.26,-.203),(side*.19,.15,-.168),(side*.09,.13,-.194),(side*.22,.01,-.15)],.009,IVORY,0,6)
    s.pipe([(side*.04,-.26,-.203),(side*.19,-.15,-.168),(side*.09,-.13,-.194),(side*.22,-.01,-.15)],.009,IVORY,0,6)
s.ball((0,0,-.208),(.104,.12,.061),STEEL,3,24,12)
ring(s,0,.1,.1,GOLD,3,.005) # Small backing rim also catches raking light.
finish(s,'RomanShield')
s=Sculpt()
s.pipe([(0,0,.04),(0,0,-.12)],[.025,.024],LEATHER,4,12)
for j in range(7):
    s.pipe([(.026*sin(a),.026*cos(a),.02-j*.017) for a in [i*tau/12 for i in range(13)]],.002,'a78a62',4,5)
s.loft([(-.019,.075,.024,0,-.12),(.019,.075,.024,0,-.12)],GOLD,3,18)
verts=[(-.035,0,-.14),(0,-.009,-.14),(.035,0,-.14),(0,.009,-.14),(-.032,0,-.57),(0,-.007,-.57),(.032,0,-.57),(0,.007,-.57),(0,0,-.70)]
ids=[s.point(p,(.59,.63,.64,1),3) for p in verts]
for f in [(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0),(4,8,5),(5,8,6),(6,8,7),(7,8,4)]:s.faces.append(tuple(ids[i] for i in f))
finish(s,'Gladius')

# Napoleonic and later winter uniforms: sewn straps, cloth caps and leather kit.
s=Sculpt(); folded(s,[(.104,.155,.145),(.13,.158,.15),(.37,.139,.136),(.405,.143,.138)],'343331',0,40,.016)
ring(s,.132,.159,.153,GOLD,3,.003);ring(s,.384,.143,.139,GOLD,3,.003)
folded(s,[(.105,.17,.118,0,-.09),(.12,.177,.128,0,-.09)],LEATHER,4,30,.01)
s.ball((0,.25,-.151),(.033,.056,.009),GOLD,3,20,10)
s.pipe([(.065,.39,.02),(.065,.48,.02),(.055,.54,.015)],[.031,.038,.01],'8b3832',0,14)
finish(s,'Shako')
s=Sculpt()
for side in [-1,1]:leather_strip(s,[(side*.2,.59,-.155),(side*.12,.42,-.185),(-side*.17,.08,-.194)],.026,IVORY)
folded(s,[(.005,.236,.182),(.05,.236,.186)],IVORY,0,30,.005)
buckle(s,0,.025,-.197,.038,.026)
finish(s,'Crossbelts')
s=Sculpt();folded(s,[(-.03,.094,.102),(.006,.106,.113),(.038,.10,.108)],'9d3c35',0,28,.025)
for side in [-1,1]:seam(s,[(side*.096,-.02,z) for z in [-.09,0,.09]],GOLD,.003)
finish(s,'Epaulette')
s=Sculpt();folded(s,[(-.268,.063,.069),(-.255,.068,.073),(-.18,.071,.077),(-.17,.069,.073)],'9a3732',0,28,.025)
ring(s,-.18,.072,.078,GOLD,3,.002)
for y in [-.2,-.235]:s.ball((.064,y,-.027),(.005,.007,.006),GOLD,3,8,4)
finish(s,'UniformCuff')
s=Sculpt();folded(s,[(-.40,.117,.035,0,.07),(-.34,.12,.032,0,.06),(-.09,.105,.04,0,.035),(.022,.108,.05,0,.02)],'d2d3c9',1,24,.055)
seam(s,[(-.109,-.37,.042),(-.103,-.20,.008),(-.098,.01,-.024)],'87877f')
finish(s,'UniformTail')
s=Sculpt();folded(s,[(.119,.154,.146),(.151,.164,.155),(.205,.147,.136),(.235,.115,.105,-.01,.018)],'d2d3c9',1,32,.02)
folded(s,[(.108,.163,.109,0,-.08),(.124,.17,.124,0,-.08)],DARK,4,30,.01)
seam(s,[(.151*sin(a),.158,-.147*cos(a)) for a in [i*tau/32 for i in range(33)]],IVORY)
finish(s,'Kepi')
s=Sculpt();s.loft([(.081,.19,.205),(.102,.193,.207),(.13,.181,.191),(.22,.153,.167),(.29,.096,.113),(.306,.03,.036)],'8b9186',3,40,.012)
ring(s,.086,.193,.208,'444b42',3,.004)
for side in [-1,1]:s.ball((side*.169,.15,-.04),(.008,.007,.006),DARK,3,8,4)
finish(s,'SteelHelmet')
s=Sculpt()
folded(s,[(.012,.232,.18),(.058,.232,.183)],LEATHER,4,30,.006);buckle(s,0,.037,-.197,.033,.025)
for side in [-1,1]:
    x=side*.135
    folded(s,[(.30,.057,.016,x,-.166),(.42,.061,.021,x,-.165),(.445,.054,.018,x,-.163)],'d2d3c9',1,16,.02)
    seam(s,[(x-.05,.425,-.186),(x,.403,-.19),(x+.05,.425,-.186)],IVORY)
    s.ball((x,.416,-.191),(.005,.005,.003),GOLD,3,8,4)
    folded(s,[(-.01,.05,.035,side*.17,-.20),(.09,.055,.04,side*.17,-.195)],LEATHER,4,18,.02)
    buckle(s,side*.17,.05,-.239,.014,.019)
finish(s,'PeriodKit')

# Festive velvet, shearling, straw and torn canvas are joint-local baked meshes.
s=Sculpt();folded(s,[(.13,.179,.165),(.17,.184,.17),(.23,.165,.15,-.025),(.27,.105,.11,-.07)],'d2d3c9',1,32,.07)
s.pipe([(.11,.22,.04),(.16,.34,.045),(.18,.45,.06)],[.014,.025,.001],GOLD,0,12)
for i in range(12):s.pipe([(.16,.32+i*.009,.045),(.12+sin(i)*.008,.32+i*.012,.03)],[.006,.001],IVORY,0,5)
finish(s,'PageCap')
s=Sculpt();folded(s,[(-.20,.108,.11),(-.15,.15,.144),(-.045,.16,.145),(.038,.115,.116)],'a4874d',0,30,.055)
for i in range(12):
    a=i*tau/12;s.pipe([(.113*sin(a),-.18,-.12*cos(a)),(.153*sin(a),-.10,-.146*cos(a)),(.12*sin(a),.025,-.12*cos(a))],.005,IVORY,0,5)
finish(s,'PageSleeve')
s=Sculpt()
for i in range(30):
    a=i*tau/30;s.loft([(.61,.029,.031,.15*sin(a),-.15*cos(a)),(.655,.036,.035,.15*sin(a),-.15*cos(a)),(.68,.027,.028,.15*sin(a),-.15*cos(a))],IVORY,0,10)
finish(s,'LinenRuff')
s=Sculpt();folded(s,[(.07,.16,.11,.08,.22),(.12,.23,.17,.08,.23),(.38,.24,.17,.07,.23),(.58,.15,.10,.09,.23),(.64,.065,.046,.11,.22)],'89704b',4,32,.07)
ring(s,.597,.084,.061,GOLD,4,.012,.11,.22)
leather_strip(s,[(.2,.63,.05),(.07,.38,-.18),(-.16,.15,-.19)],.02)
finish(s,'GiftSack')
s=Sculpt()
for y,rx,rz in [(.035,.255,.186),(.628,.145,.139)]:
    for i in range(50):
        a=tau*i/50;s.ball((rx*sin(a),y,-rz*cos(a)),(.018,.025,.019),'d4cfba',0,10,5)
for j in range(25):s.ball((0,.10+j*.02,-.18),(.026,.014,.018),'d4cfba',0,10,5)
finish(s,'ShearlingEdges')
s=Sculpt()
for i in range(14):
    a=tau*i/14;s.ball((.061*sin(a),-.26,-.066*cos(a)),(.016,.022,.016),'d4cfba',0,8,5)
finish(s,'ShearlingCuff')
s=Sculpt()
for x,y,w,h in [(-.13,.37,.066,.075),(.14,.20,.055,.055)]:
    folded(s,[(y-h,w,.008,x,-.178),(y+h,w,.011,x,-.178)],'826348',4,14,.03)
    for k in range(9):
        u=(k/8-.5)*w*1.8;seam(s,[(x+u-.003,y-h+.008,-.193),(x+u+.003,y-h-.004,-.193)],IVORY,.0015)
for side in [-1,1]:s.pipe([(side*.22,.08,.11),(side*.23,.08,-.12),(0,.08,-.203)],.012,'9b865d',4,8)
finish(s,'ScarecrowPatches')
for name,y in [('CuffStraw',-.27),('BootStraw',-.29)]:
    s=Sculpt()
    for i in range(24):
        a=i*2.39996;x=.055*sin(a);z=.055*cos(a)
        s.pipe([(x,y,z),(x*1.4,y-.07,z*1.4),(x*1.6,y-rng.uniform(.10,.16),z*1.6)],[.0038,.003,.0007],rng.choice(['a88e4d','bca15a','d1bd79']),0,5)
    finish(s,name)
s=Sculpt()
for side in [-1,1]:
    for i in range(5):
        x=side*(.06+i*.036);y=.025-rng.random()*.05
        folded(s,[(y-.18,.014,.008,x,-.165),(y-.08,.022,.012,x,-.174),(y+.05,.025,.012,x,-.175)],'d2d3c9',1,10,.07)
finish(s,'TatteredHem')
# Personal silhouettes: a felt brim, asymmetric ram horns and carved wood.
s=Sculpt();folded(s,[(.105,.237,.21),(.116,.242,.215),(.126,.18,.165),(.15,.148,.142),(.24,.13,.123),(.263,.086,.078)],'65533c',4,48,.018)
ring(s,.152,.149,.143,LEATHER,4,.008)
buckle(s,.11,.17,-.10,.015,.012);finish(s,'RangerHat')
s=Sculpt()
for side in [-1,1]:
    s.pipe([(side*.09,.11,.005),(side*.14,.19,.02),(side*.15,.29,.035),(side*.12,.38,.03),(side*.087,.415,.006)],[.049,.044,.033,.018,.001],'45382e',4,16)
    for j in range(9):
        y=.15+j*.022;x=side*(.12+.025*sin(j*.3))
        ring(s,y,.041-j*.0027,.038-j*.0025,'736250',4,.002,x,.02,18)
finish(s,'DevilHorns')
s=Sculpt()
folded(s,[(.29,.062,.015,0,-.17),(.57,.068,.018,0,-.156)],IVORY,0,16,.015)
for side in [-1,1]:
    s.pipe([(side*.08,.59,-.158),(side*.12,.49,-.185),(side*.052,.31,-.18)],[.034,.044,.014],'483b34',4,10)
s.pipe([(0,.55,-.184),(0,.47,-.196),(0,.35,-.20)],[.012,.018,.004],DARK,4,10)
finish(s,'DevilWaistcoat')
s=Sculpt();ring(s,0,.23,.23,GOLD,3,.011,n=64)
for j in range(24):
    a=j*tau/24;s.ball((.23*sin(a),.002,-.23*cos(a)),(.005,.006,.005),'d2b872',3,8,4)
finish(s,'Halo')
s=Sculpt();s.pipe([(0,.02,0),(0,-.16,0)],.024,LEATHER,4,16)
s.pipe([(-.13,-.14,0),(0,-.17,-.012),(.13,-.14,0)],.017,GOLD,3,12)
s.ball((0,.045,0),(.034,.043,.028),GOLD,3,16,9)
ids=[s.point(p,(.65,.72,.76,1),3) for p in [(-.039,-.18,0),(0,-.18,-.012),(.039,-.18,0),(0,-.18,.012),(-.027,-.79,0),(0,-.79,-.008),(.027,-.79,0),(0,-.79,.008),(0,-.91,0)]]
for f in [(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0),(4,8,5),(5,8,6),(6,8,7),(7,8,4)]:s.faces.append(tuple(ids[i] for i in f))
finish(s,'AngelSword')
s=Sculpt()
folded(s,[(-.19,.071,.085),(-.14,.13,.14),(-.065,.17,.166),(.035,.185,.16),(.14,.15,.132),(.20,.105,.09),(.218,.035,.035)],'73816b',0,36,.022)
s.loft([(-.06,.045,.08,0,-.14),(.02,.06,.10,0,-.16),(.08,.044,.067,0,-.15)],'78866f',0,20)
s.ball((0,-.048,-.237),(.063,.035,.048),'849078',0,24,12)
for side in [-1,1]:
    s.ball((side*.074,.039,-.153),(.034,.018,.018),'303b2b',0,20,10)
    s.ball((side*.075,.04,-.17),(.017,.012,.005),'8b8e50',0,14,7)
    s.ball((side*.075,.04,-.175),(.007,.011,.002),DARK,0,10,6)
    s.pipe([(side*.028,.068,-.16),(side*.08,.092,-.163),(side*.13,.066,-.127)],[.018,.03,.011],'56694c',0,16)
    s.pipe([(side*.145,.015,0),(side*.235,.045,.022),(side*.29,.13,.045)],[.061,.04,.003],'718264',0,18)
    s.pipe([(side*.09,-.13,-.146),(side*.10,-.09,-.184),(side*.086,-.042,-.199)],[.018,.015,.001],IVORY,0,14)
s.pipe([(-.08,-.12,-.172),(0,-.13,-.186),(.08,-.12,-.172)],.008,DARK,0,12)
for j in range(18):
    a=j*2.3999;s.pipe([(.15*sin(a),.13,-.13*cos(a)),(.18*sin(a),.19,-.14*cos(a)),(.17*sin(a),.22,-.13*cos(a))],[.018,.018,.001],rng.choice(['495742','5b694b','75805a']),0,6)
finish(s,'TrollFace')
s=Sculpt();folded(s,[(.10,.265,.21),(.20,.30,.24),(.43,.335,.25),(.53,.325,.22),(.64,.21,.17)],'4e5a42',4,40,.055)
for side in [-1,1]:
    for i in range(30):
        x=side*(.18+rng.random()*.14);y=.43+rng.random()*.18;z=rng.uniform(-.12,.16)
        s.pipe([(x,y,z),(x*1.06,y-.055,z+.015),(x*1.09,y-.10,z+.022)],[.015,.012,.001],rng.choice(['4b593a','637347','7b8251']),0,6)
finish(s,'TrollVest')
s=Sculpt();s.pipe([(0,-.25,0),(.015,-.50,.01),(-.008,-.81,0),(.01,-1.06,.01)],[.041,.049,.092,.11],'66503b',4,20)
s.ball((.01,-1.08,.01),(.13,.19,.12),'59432e',4,28,16)
for i in range(12):
    a=i*tau/12;s.pipe([(.041*sin(a),-.3,.041*cos(a)),(.052*sin(a),-.62,.052*cos(a)),(.12*sin(a),-1.05,.12*cos(a)),(.09*sin(a),-1.2,.09*cos(a))],[.0018,.002,.003,.001],'8d7759',4,5)
finish(s,'RootClub')
# Narrow carved spectacle rings, strap keepers and smoked lenses.
s=Sculpt()
for side in [-1,1]:
    s.ball((side*.048,.025,-.109),(.039,.029,.012),'4d5047',3,24,9)
    for z in [-.108,-.118]:
        s.pipe([(side*.048+.039*sin(a),.025+.029*cos(a),z) for a in [i*tau/25 for i in range(26)]],.0035,'795e42',3,7)
    s.pipe([(side*.087,.033,-.108),(side*.114,.042,-.049),(side*.112,.045,.035),(side*.075,.048,.091)],.008,'513828',4,7)
s.pipe([(-.015,.026,-.119),(0,.035,-.126),(.015,.026,-.119)],.004,GOLD,3,8)
finish(s,'SmokedGoggles')
# Moss and shredded cloth along the collar of the risen hunter.
s=Sculpt()
for side in [-1,1]:
    for i in range(15):
        a=side*(.26+i*.14)
        x=.175*sin(a);z=-.15*cos(a)
        s.pipe([(x,.593,z),(x*1.19,.537,z*1.17),(x*1.32,.488-.104*rng.random(),z*1.28)],[.016,.011,.001],rng.choice(['584936','6a6a48','7c7355']),4,6)
finish(s,'RagCollar')
# The rider's gorget is genuinely hollow. Its rolled lip surrounds a dark
# empty interior rather than placing a solid sphere where a head should be.
s=Sculpt();loops=[]
for y,rx,rz in [(.60,.153,.137),(.66,.173,.151),(.735,.159,.141),(.745,.151,.134),(.735,.138,.121),(.66,.144,.123),(.60,.133,.115)]:
    loops.append([s.point((rx*sin(a),y,-rz*cos(a)),(.29,.31,.34,1) if len(loops)<4 else (.08,.075,.085,1),3) for a in [i*tau/48 for i in range(48)]])
for lower,upper in zip(loops,loops[1:]+loops[:1]):
    for i in range(48):s.faces.append((lower[i-1],upper[i-1],upper[i],lower[i]))
for y,rx,rz in [(.654,.176,.154),(.738,.157,.14)]:ring(s,y,rx,rz,'a58e5e',3,.0035,n=48)
for j in range(18):
    a=j*tau/18;s.ball((.175*sin(a),.668,-.152*cos(a)),(.0045,.0045,.0045),GOLD,3,8,5)
finish(s,'HorseGorget')
s=Sculpt()
s.loft([(.06,.205,.175),(.09,.222,.191),(.19,.245,.211),(.37,.272,.222),(.49,.264,.21),(.575,.219,.172),(.608,.147,.13)],'565e66',3,56)
for j in range(9):
    x=(j-4)*.048
    s.pipe([(x*.73,.12,-.19+.034*(x/.20)**2),(x,.35,-.227+.062*(x/.20)**2),(x*.87,.51,-.205+.055*(x/.20)**2),(x*.54,.575,-.167+.033*(x/.20)**2)],[.002,.006,.005,.0015],'929391',3,8)
for y,rx,rz in [(.10,.224,.194),(.19,.248,.214)]:ring(s,y,rx,rz,GOLD,3,.0035,n=48)
for side in [-1,1]:
    leather_strip(s,[(side*.20,.14,-.146),(side*.232,.31,-.151),(side*.22,.48,-.137)],.013)
    buckle(s,side*.232,.29,-.171,.018,.022)
    for y in [.14,.24,.45,.53]:s.ball((side*.17,y,-.191),(.005,.005,.003),GOLD,3,8,5)
finish(s,'HorseCuirass')
s=Sculpt()
for j in range(4):
    yy=.046-j*.043;rx=.147-j*.008
    s.loft([(yy-.029,rx,.166),(yy,rx+.009,.174),(yy+.018,rx*.89,.15)],'596169',3,32)
    ring(s,yy-.024,rx+.002,.167,GOLD,3,.0028)
for j in range(5):s.ball(((j-2)*.038,.048,-.145),(.004,.004,.004),GOLD,3,8,4)
finish(s,'HorsePauldron')
s=Sculpt();loops=[]
for row in range(18):
    f=row/17;y=.58-f*1.0;half=.19+.26*f;z=.19+.14*f
    ring_points=[]
    for i in range(27):
        u=i/26*2-1;wave=sin(u*4*pi+f*.6)*(.016+.026*f)
        ring_points.append(s.point((u*half,y-f*.025*cos(u*7*pi),z+wave),(.30+.035*cos(u*4*pi),.075,.10,1),1))
    loops.append(ring_points)
for low,high in zip(loops,loops[1:]):
    for j in range(26):
        face=(low[j],high[j],high[j+1],low[j+1]);s.faces.extend([face,tuple(reversed(face))])
for side in [-1,1]:
    s.pipe([(side*(.19+.26*f),.58-f*1.0,.19+.14*f+sin(side*4*pi+f*.6)*(.016+.026*f)) for f in [i/17 for i in range(18)]],.0035,'a47b4e',0,6)
finish(s,'HorseCape')
s=Sculpt();s.pipe([(0,-.27,0),(0,-.45,0)],.025,LEATHER,4,16)
for j in range(8):ring(s,-.28-j*.021,.026,.026,'987950',4,.0025,n=18)
s.ball((0,-.25,0),(.035,.041,.027),GOLD,3,18,10)
s.pipe([(-.16,-.44,.025),(-.10,-.48,0),(0,-.465,-.01),(.10,-.48,0),(.16,-.44,.025)],[.009,.02,.022,.02,.009],GOLD,3,12)
finish(s,'HorseHilt')
s=Sculpt()
ids=[s.point(p,(.58,.62,.65,1),3) for p in [(-.049,-.48,0),(0,-.48,-.016),(.049,-.48,0),(0,-.48,.016),(-.029,-1.22,0),(0,-1.22,-.009),(.029,-1.22,0),(0,-1.22,.009),(0,-1.38,0)]]
for f in [(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0),(4,8,5),(5,8,6),(6,8,7),(7,8,4)]:s.faces.append(tuple(ids[i] for i in f))
finish(s,'HorseBlade')
s=Sculpt()
for side in [-1,1]:
    s.pipe([(side*.05,-.49,0),(side*.045,-.69,0),(side*.037,-.91,0),(side*.029,-1.2,0),(0,-1.38,0)],[.006,.007,.006,.005,.001],'ee8734',0,6)
for j in range(6):
    y=-.64-j*.095;s.pipe([(-.008,y,-.016),(0,y-.022,-.017),(.011,y-.006,-.016)],.0027,'efac51',0,5)
finish(s,'HorseBladeEmbers')
# Loft rows can run either direction. Recalculate solid accessory normals in
# Blender; leave the intentionally open curved shield sheet's facing intact.
import bmesh
for obj in bpy.data.objects:
    if obj.type!='MESH' or obj.name in ['RomanShield','HorseCape']:continue
    bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(obj.data);bm.free()
write('character_costumes')
