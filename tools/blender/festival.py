"""Wolf Island costume sculptures. Run in Blender background mode."""
import sys,random,math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy, Sculpt, empty, write, sin, cos, pi, tau, tint
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(1016)
r=random.uniform
cream='efe3cb'
snow='d8e8ec'
coal='24272c'
wool='d4c9ba'
twig='614337'
gold='bf9152'
root=empty('Wardrobe')

def ring(s,y,x,z,rx,rz,t,col,tag=0,n=30):
    s.pipe([(x+rx*sin(i*tau/n),y,z+rz*cos(i*tau/n)) for i in range(n+1)],t,col,tag,5)
def rough(s,x,y,z,w,h,d,col,amt=.02,n=24,m=13):
    if col==snow:
        # Packed handfuls leave a gently irregular silhouette, shallow scoops
        # and granular crust. Bake it once; mobs share the resulting mesh.
        n=max(n,32 if w>.2 else 14);m=max(m,18 if w>.2 else 8)
        def packed(p,a,j):
            u=(p[0]-x)/w;v=(p[1]-y)/h;q=(p[2]-z)/d
            broad=sin(5*u+2*v)*cos(6*q-v)+.48*sin(10*v+4*q)*cos(8*u-q)
            crust=sin(31*u+9*q)*sin(29*v-13*q)+.45*cos(51*u-37*v+23*q)
            amount=.034*broad+.007*crust
            return (x+(p[0]-x)*(1+amount),y+(p[1]-y)*(1+amount),z+(p[2]-z)*(1+amount)),.95+.035*broad+.008*crust
        s.loft([(y+h*sin(t),w*cos(t),d*cos(t),x,z) for t in [(i/m-.5)*(pi-.05) for i in range(m+1)]],col,5,n,edit=packed)
        # Tiny embedded broken ice grains: low facets catch oblique light,
        # never floating above the body or creating extra draw calls.
        for i in range(22 if w>.2 else 6):
            a=i*2.399963;v=r(-.82,.91);radius=math.sqrt(1-v*v)
            u=sin(a)*radius;q=cos(a)*radius
            base=(x+w*u,y+h*v,z+d*q)
            p,_=packed(base,a,0);size=r(.0028,.0075)*(1 if w>.2 else .6)
            ids=[s.point((p[0]+dx*size,p[1]+dy*size,p[2]+dz*size),tint('d9e7e8'),5) for dx,dy,dz in [(-1,0,-.6),(1,0,-.6),(0,0,1),(0,.9,0)]]
            s.faces.extend(tuple(ids[j] for j in f) for f in [(0,2,1),(0,1,3),(1,2,3),(2,0,3)])
        return
    def shift(p,a,j):
        v=(.4*sin(9*a+j*.3)+.22*cos(13*a+j*2.1)+.35*sin(4*a-j*.6)+r(-.36,.36))*amt
        return (p[0]+w*v*sin(a),p[1]+h*r(-amt,amt)*.36,p[2]-d*v*cos(a)),1.0+v*.8
    s.loft([(y+h*sin(t),w*cos(t),d*cos(t),x,z) for t in [(i/m-.5)*(pi-.05) for i in range(m+1)]],col,0,n,edit=shift)
from trimmings import winter
def done(s,name):
    winter(s,name)
    s.finish(name,root)
def mitten():
    s=Sculpt()
    s.loft([(-.09,.07,.063),(-.036,.088,.065),(.024,.084,.068),(.085,.078,.051),(.124,.037,.032),(.13,.018,.018)],wool,1,14,.045)
    s.pipe([(-.048,-.03,.018),(-.088,.01,.048),(-.09,.057,.079),(-.085,.069,.075)],[.04,.04,.027,.01],wool,1,10)
    for i in range(4):
        ring(s,-.09+i*.011,0,0,.082,.069,.01,cream,n=16)
    done(s,'Mitten')
mitten()
s=Sculpt()
rough(s,0,.43,0,.46,.43,.46,snow)
rough(s,0,1.04,0,.36,.36,.35,snow)
for y,z in [(.5,.45),(.73,.34),(.93,.33),(1.13,.34)]: rough(s,0,y,z,.035,.039,.023,coal,.25,9,5)
s.loft([(1.216,.246,.25),(1.26,.317,.313),(1.31,.329,.319),(1.365,.313,.30),(1.392,.269,.25)],wool,1,40,.055)
for i in range(36):
    a=tau*i/36
    s.pipe([(.321*sin(a+f*.04),1.304+.040*f,.32*cos(a+f*.04)) for f in [-1,0,1]],.007,'f5e5d5' if i%2 else 'a99e92',1,5)
done(s,'SnowBody')
for variant in range(3):
    s=Sculpt()
    rough(s,0,0,0,.285,.285,.275,snow,.027,28,16)
    for side in [-1,1]:
        rough(s,side*.092,.051,.25,.033,.034,.025,coal,.13,10,5)
        s.ball((side*.092-.007,.061,.274),(.007,.007,.006),cream,0,6,4)
        s.pipe([(side*.04,.096,.263),(side*.1,.131,.229),(side*.145,.128,.203)],[.007,.015,.007],coal)
    for k in range(-3,4):
        x=k*.042
        y=-.14+.034*(k/3)**2
        rough(s,x,y,math.sqrt(.275**2-x*x-y*y)+.008,.017,.016,.015,coal,.17,8,5)
    s.pipe([(0,.005,.24),(.006,.002,.30),(.008,-.012,.406),(.018,-.037,.49),(.014,-.036,.524)],[.052,.049,.028,.011,.002],'d47725',0,12)
    for i in range(5):
        s.pipe([(-.033+i*.006,.027-i*.008,.29+i*.039),(.006,.034-i*.009,.302+i*.039),(.041-i*.004,.014-i*.008,.29+i*.039)],.0024,'843d20',0,4)
    if variant==0:
        s.loft([(.14,.275,.272),(.206,.276,.26),(.33,.213,.207),(.36,.143,.14),(.38,.022,.022)],wool,1,36,.064)
        for i in range(46):
            a=tau*i/46
            s.pipe([(.281*sin(a),.145,.279*cos(a)),(.278*sin(a),.211,.271*cos(a))],.018,'c7b4a6' if i%2 else 'ddd0bf',1,6)
        rough(s,.02,.40,0,.074,.075,.072,cream,.146,12,9)
    elif variant==1:
        s.loft([(.167,.312,.309),(.185,.31,.308),(.19,.188,.186),(.385,.199,.198),(.438,.212,.207),(.45,.2,.195)],'273543',4,32)
        s.loft([(.2,.192,.193),(.268,.194,.196)],wool,1,28)
        ring(s,.268,0,0,.195,.197,.005,gold,3)
        for j in range(4):s.ball((.12+.017*j,.245+sin(j*4)*.01,.162-j*.011),(.02,.022,.02),'ba3238')
    else:
        s.loft([(.15,.27,.264),(.265,.219,.203),(.36,.166,.139,.05),(.411,.079,.065,.127),(.40,.015,.016,.23)],wool,1,28,.09)
        for i in range(4):ring(s,.14+i*.014,0,0,.27,.27,.015,cream)
        rough(s,.237,.375,0,.066,.067,.07,cream,.1,12,7)
    done(s,'CoalHat'+str(variant))
s=Sculpt()
for j in range(2):
    x=.15*j
    h=.46 if j==0 else .30
    s.loft([(-h,.075,.022,x-.025,.033-j*.05),(-h*.44,.076,.026,x,.027-j*.05),(0,.075,.033,x,0)],wool,1,16,.09)
    for k in range(8):
        u=x+.016*(k-3.5)-.025
        s.pipe([(u,-h+.012,.032-j*.05),(u-.017,-h-r(.044,.09),.032-j*.05)],[.009,.006],wool,1,5)
    for i in range(3):
        ring(s,-h+.04+i*.029,x-.02, .03-j*.05,.076,.022,.008,cream,n=14)
done(s,'Fringe')
for key,rad in [('Bough',.033),('Branch',.025)]:
    s=Sculpt()
    s.pipe([(0,0,0),(.014,.33,-.01),(-.009,.56,.015),(.01,.89,-.012),(0,1,0)],[rad*1.2,rad,rad*1.1,rad,rad*.84],twig,4,9)
    for j in range(4):
        a=tau*j/4
        s.pipe([(0,.25+j*.16,0),(.09*sin(a),.43+j*.16,.064*cos(a)),(.115*sin(a+.3),.48+j*.16,.07*cos(a+.3))],[.012,.009,.003],'80593c')
    done(s,key)
for name,w,h,d in [('SnowBoot',.195,.087,.243),('Snowball',.135,.135,.135)]:
    s=Sculpt()
    rough(s,0,0,0,w,h,d,snow,.046,14,8)
    done(s,name)
# Curved layered wing vanes with separate shafts and tapered tips.
for side,letter in [(-1,'L'),(1,'R')]:
    s=Sculpt()
    for layer,count in enumerate([15,12,10]):
        for i in range(count):
            u=i/(count-1)
            spread=1-layer*.225
            x=side*(.38+u*1.17)*spread
            y=(.63-.43*u-.94*u*u)*spread
            z=-.065-.27*u+.042*layer
            col=['e9e5d7','fdf8e4','e6dece','d8d7ce'][i%4]
            loops=[]
            for a,width in [(0,.033),(.37,.12),(.66,.13),(.86,.091),(.97,.031),(1,.002)]:
                a0=x*(.11+.89*a)
                b=y*a+.29*sin(a*pi)
                loops.append([s.point((a0+side*width*k*(.76-u*1.21),b+width*k*(.68+u*.42),z*a+.023*abs(k)),tint(col,.85+.15*a-.07*abs(k)),0) for k in [-1,0,1]])
            for j in range(len(loops)-1):
                for k in range(2):
                    f=(loops[j][k],loops[j+1][k],loops[j+1][k+1],loops[j][k+1])
                    s.faces.extend([f,tuple(reversed(f))])
            if layer==0:s.pipe([(x*.2,y*.2+.14,z*.2),(x*.6,y*.6+.28,z*.6),(x*.95,y*.95+.025,z*.95)],[.011,.007,.001],cream,0,4)
    done(s,'Flight'+letter)
s=Sculpt()
for i in range(88):
    a=r(-1.18,1.18)
    x=.095*sin(a)
    z=-.128*cos(a)
    y=-.038-r(0,.056)
    d=r(.13,.278)-abs(x)*.6
    s.pipe([(x*(1-.22*t)+.006*sin(t*9+i),y-d*t,z-.043*sin(pi*t*.86)+.005*sin(i*4+t*6)) for t in [0,.28,.52,.8,1]],[.015,.016,.014,.009,.001],random.choice(['cfc6b8','e4e0d6','f2ede5','c1b7aa']),0,5)
for sign in [-1,1]:
    s.pipe([(0,-.035,-.13),(sign*.047,-.052,-.143),(sign*.089,-.083,-.133),(sign*.104,-.069,-.135)],[.019,.023,.018,.005],cream,0,8)
done(s,'WinterBeard')
s=Sculpt()
def grooves(p,a,j):
    d=cos(10*a+.12*sin(j*.4))
    return (p[0]*(1+d*.034),p[1],p[2]*(1+d*.021)),.91+.085*d+.045*sin(18*a+j*.14)
s.loft([(.27*sin(t),.306*max(.03,cos(t))**.83,.27*max(.03,cos(t))**.83) for t in [(i/24-.5)*pi for i in range(25)]],'d86d1e',0,90,edit=grooves)
s.pipe([(0,.235,0),(.008,.322,.018),(.042,.363,.013),(.077,.394,.009)],[.059,.039,.035,.021],'565731',4,12)
for i in range(9):
    a=i*tau/9
    s.pipe([(.054*sin(a),.24,.054*cos(a)),(.039*sin(a)+.005,.319,.037*cos(a)+.018),(.026*sin(a)+.048,.37,.031*cos(a)+.011)],[.009,.007,.002],'767140',0,4)
done(s,'RibbedLantern')
# An original pine imp with whiskers, amber eyes, swept ears and a spruce crown.
s=Sculpt()
s.loft([(-.175,.076,.086),(-.11,.163,.134),(-.045,.199,.163),(.045,.182,.141),(.123,.143,.122),(.166,.091,.094),(.175,.047,.044)],'72914c',0,28,.06)
s.ball((0,-.074,-.122),(.13,.068,.074),'a0aa6a',0,18,10)
s.ball((0,-.019,-.179),(.046,.035,.042),'403331')
s.pipe([(-.088,-.089,-.175),(-.047,-.108,-.187),(0,-.114,-.185),(.058,-.099,-.187),(.09,-.084,-.171)],.005,'372924')
for side in [-1,1]:
    s.pipe([(side*.132,0,0),(side*.209,.054,.024),(side*.278,.153,.046)],[.058,.041,.005],'668149',0,10)
    s.pipe([(side*.147,.009,-.039),(side*.213,.056,-.016),(side*.262,.135,.03)],[.028,.019,.003],'ae805e')
    s.ball((side*.079,.034,-.128),(.049,.041,.021),'364331')
    s.ball((side*.077,.035,-.142),(.035,.031,.014),'c7923e',3)
    s.ball((side*.076,.034,-.155),(.014,.021,.008),'181717')
    s.ball((side*.069,.046,-.163),(.006,.006,.003),cream,0,6,4)
    for k in range(7):
        s.pipe([(side*.035,.066+k*.002,-.146),(side*.088,.075+k*.002,-.132),(side*.14,.109-k*.003,-.114)],[.009,.014,.001],'44572f')
    for k in range(52):
        a=r(.6,2.9); y=r(-.084,.09)
        s.pipe([(side*.169*sin(a),y,-.128*cos(a)),(side*.197*sin(a),y-.038,-.16*cos(a)),(side*.211*sin(a),y-r(.058,.11),-.162*cos(a)+.015)],[.014,.012,.0005],random.choice(['64804b','738f4c','91a762','a5a967']),0,4)
s.loft([(.122,.164,.151),(.173,.157,.147),(.25,.111,.103,-.035),(.305,.052,.067,-.09),(.301,.018,.024,-.153)],'883c2e',4,21,.07)
ring(s,.149,0,0,.166,.15,.02,'b2874b',4)
for i in range(10):
    a=i*tau/10
    s.ball((.169*sin(a),.15,.155*cos(a)),(.009,.009,.009),gold,3,6,4)
done(s,'PineImp')
# Fitted ceremonial coat, matching mitre and curled ferrule.
s=Sculpt()
s.loft([(.11,.144,.133),(.126,.149,.136),(.177,.154,.139),(.255,.14,.114),
        (.362,.113,.088),(.449,.068,.04),(.507,.012,.01)],'882136',0,28,.018)
for y in [.123,.164]:ring(s,y,0,0,.15,.139,.006,gold,3)
for side in [-1,1]:
    s.pipe([(side*.138,.17,-.052),(side*.116,.29,-.054),(side*.088,.36,-.054),(side*.007,.5,-.014)],.005,gold,3)
s.pipe([(0,.135,-.141),(0,.256,-.12),(0,.36,-.092),(0,.45,-.044)],[.016,.016,.015,.009],gold,3,10)
s.pipe([(-.084,.313,-.084),(0,.313,-.107),(.084,.313,-.084)],.013,gold,3)
for i in range(15):
    a=tau*i/15
    s.ball((.148*sin(a),.143,.138*cos(a)),(.006,.006,.006),gold,3,6,4)
done(s,'Mitre')
s=Sculpt()
s.pipe([(.03,-1.0,-.085),(.03,-.97,-.085),(.03,.666,-.085),(.03,.75,-.085)],[.021,.016,.016,.027],'a37746',3,9)
s.pipe([(.03+.106*(1-cos(a)),.743+.125*sin(a),-.085) for a in [i*.166 for i in range(30)]],.017,gold,3,9)
for i in range(5):ring(s,.654+i*.019,.03,-.085,.026,.026,.006,gold,3,14)
s.ball((.125,.616,-.085),(.025,.028,.025),'a5382c',3)
done(s,'Crozier')
for name,colour,length in [('Cape','8d2035',.71),('Linen','e1dac2',.445)]:
    s=Sculpt()
    s.loft([(-length,.342,.265),(.063-length,.34,.258),(.19-length,.308,.223),
            (-.028,.266,.194),(.061,.253,.19),(.213,.249,.186)],colour,0,48,.102)
    for j in range(3):ring(s,.018+j*.012-length,0,0,.347,.271,.006,gold,3,n=42)
    for k in [-1,1]:
        for i in range(4):
            x=k*(.139+i*.013)
            s.pipe([(x*1.31,-length+.044,-.215),(x*1.18,.17-length,-.196),(x,.03,-.162),
                    (x,.28,-.166),(x,.516,-.153),(x*.76,.599,-.148)],.009,gold if i in [0,3] else '99382e',3 if i in [0,3] else 0,7)
    done(s,name)
# One continuous lacquered sleigh with moulded valances, curled runners and stitched seat.
s=Sculpt()
s.loft([(.268,.47,.752,0,.17),(.282,.512,.77,0,.17),(.328,.552,.855,0,.17),(.407,.554,.859,0,.17)],'752324',4,36)
s.loft([(.377,.423,.424,0,.39),(.407,.444,.425,0,.39),(.48,.44,.424,0,.395),(.515,.391,.377,0,.39)],'4d302b',4,32,.055)
s.loft([(.34,.44,.145,0,.88),(.56,.479,.131,0,.896),(.871,.496,.098,0,.974),
        (.985,.441,.112,0,.994),(1.04,.316,.094,0,1.02)],'852334',4,32,.025)
for side in [-1,1]:
    x=.498*side
    curve=[(x,.14,1.15),(x,.105,.92),(x,.096,.41),(x,.092,-.644),(x,.126,-.826),(x,.206,-.941),(x,.303,-.952),(x,.376,-.90),(x,.4,-.828),(x,.36,-.784)]
    s.pipe(curve,.041,'482926',4,10)
    s.pipe([(a+.033*side,b,c) for a,b,c in curve],.011,gold,3)
    for z in [.72,.044,-.442]:
        s.pipe([(x,.111,z),(x,.278,z+.13),(x,.35,z+.135)],[.039,.06,.054],'773337',4)
    profile=[(-.755,.67),(-.656,.732),(-.514,.616),(-.25,.538),(.09,.51),(.43,.62),(.678,.814),(.848,.962),(.986,.981)]
    loops=[]
    for z,y in profile:
        rings=[(x-side*.036,.285,z),(x+side*.039,.285,z),(x+side*.061,y-.071,z),(x+side*.039,y,z),(x-side*.039,y,z)]
        loops.append([s.point(pt,tint('872332',.76+.07*i),4) for i,pt in enumerate(rings if side<0 else reversed(rings))])
    s.skin(loops)
    s.pipe([(x,y,z) for z,y in profile],.023,gold,3,8)
    s.pipe([(x+side*.061,y-.09,z) for z,y in profile],.008,gold,3,6)
    for z,y in profile:s.ball((x+side*.059,y-.121,z),(.013,.013,.013),gold,3,6,4)
    s.pipe([(x,.54,-.56),(side*.52,.64,-2.19),(side*.58,.77,-3.83)],.012,'886441',4,5)
s.loft([(.512,.233,.159,.062,.732),(.586,.318,.182,.032,.734),(.813,.287,.172,.04,.746),
        (1.021,.092,.083,.097,.715),(1.067,.117,.092,.098,.717),(1.119,.15,.119,.14,.739)],'755242',4,20,.17)
ring(s,1.032,.099,.723,.114,.102,.018,gold)
done(s,'Sleigh')
s=Sculpt()
s.loft([(-.099,.228,.202),(.018,.291,.26),(.18,.333,.285),(.289,.352,.289),(.37,.338,.272),(.49,.316,.225),(.548,.298,.203),(.59,.245,.204),(.64,.143,.146)],'9e2434',0,36,.048)
s.loft([(.073,.319,.287),(.091,.331,.292),(.142,.342,.296),(.156,.332,.29)],'382725',4,36)
s.pipe([(-.059,.079,-.296),(.059,.079,-.296),(.059,.157,-.296),(-.059,.157,-.296),(-.059,.079,-.296)],.012,gold,3)
for j in range(27):
    y=.169+j*.016
    s.ball((.004*sin(j*3.4),y,-.296+.103*(j/27)**1.86),(.045,.018,.022),cream,0,8,5)
done(s,'WinterCoat')
write('festival')
