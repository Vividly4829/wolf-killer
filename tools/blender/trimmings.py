"""Close-up costume and creature details, appended before each Blender joint is exported."""
from math import cos,sin,tau,pi
from random import Random
from sculpt import tint

def disk(s,c,r,paint,tag=3):
    x,y,z=c
    s.pipe([(x,y,z+.004),(x,y,z),(x,y,z-.004)],[r*.82,r,r*.82],paint,tag,10)

def rope(s,r,h,depth,width=.005,paint='ae986d',count=34):
    for start in [0,pi]:
        pts=[]
        for i in range(count*3+1):
            a=i*tau/(count*3);angle=a*count+start
            off=.56*width*cos(angle)
            pts.append(((r+off)*sin(a),h+.56*width*sin(angle),-(depth+off)*cos(a)))
        s.pipe(pts,width*.62,paint,4,5)

def seam(s,path,col='b29b73',width=.0016):
    s.pipe(path,width,col,0,4)

def ornament(s,name):
    rng=Random(634+sum(map(ord,name)))
    gold='b49356'
    if name=='RomanShield':
        # Curved enamel border, individual nail heads, scales and a radial sunburst.
        def plate(x,y):return (x,y,-.217+.13*(x/.32)**2)
        for side in [-1,1]:
            for radius in [.259,.275]:
                seam(s,[plate(side*radius,k*.047) for k in range(-10,11)],gold,.003)
                seam(s,[plate(k*.027,side*(.175+radius)) for k in range(-10,11)],gold,.004)
            for n in range(7):
                for sign in [-1,1]:
                    x=side*(.056+n*.029);y=sign*(.354-.014*n)
                    s.pipe([plate(x-.012*side,y-.058*sign),plate(x,y),plate(x+.015*side,y+.047*sign)],[.004,.012,.001],'c79448',3,5)
        for j in range(22):
            a=tau*j/22
            p=plate(.129*sin(a),.146*cos(a))
            disk(s,p,.006,gold)
            s.pipe([p,plate(.15*sin(a),.184*cos(a))],[.007,.001],'cca152',3,6)
    elif name=='RomanHelmet':
        s.pipe([(0,.128,.139),(0,.23,.085),(0,.234,0),(0,.219,-.114),(0,.073,-.171)],.019,gold,3,8)
        for side in [-1,1]:
            for i in range(6):
                a=.26+i*.235
                disk(s,(side*.167*sin(a),.092,-.158*cos(a)),.006,gold)
            seam(s,[(side*.015,.064,-.166),(side*.088,.084,-.149),(side*.134,.061,-.109)],'dfbf76',.009)
    elif name in ['Shako','Kepi','SteelHelmet','RangerHat']:
        felt=name in ['Shako','Kepi','RangerHat']
        h={'Kepi':.17,'Shako':.166,'SteelHelmet':.163,'RangerHat':.188}[name]
        radius=.159 if felt else .177
        if felt:rope(s,radius,h,.153,.004,'c1aa73' if name!='RangerHat' else '816c50',19)
        for side in [-1,1]:
            for j in range(3):
                disk(s,(side*(radius-.01*j),h-.02,-.067-.03*j),.007,'a28b59' if felt else '484d4a')
            if name in ['Shako','SteelHelmet']:
                s.pipe([(side*.14,.106,-.048),(side*.108,-.025,-.062),(side*.071,-.105,-.077),(0,-.139,-.071)],[.009,.008,.007,.007],'45382e',4,6)
    elif name in ['Crossbelts','PeriodKit','RomanCuirass','TrollVest','DevilWaistcoat','HorseCuirass']:
        leather='664838' if name!='TrollVest' else '675739'
        depth=.265 if name=='TrollVest' else .202
        for side in [-1,1]:
            x=.127*side
            if name in ['PeriodKit','TrollVest','HorseCuirass']:
                s.pipe([(side*.19,.581,-depth*.65),(x,.467,-depth),(side*.064,.242,-depth*.987),(side*.031,.138,-depth*.882)],.014,leather,4,8)
                for i in range(6):
                    y=.462-.038*i
                    disk(s,(x-side*i*.011,y,-depth-.014),.0045,gold)
            if name=='Crossbelts':
                for i in range(4):
                    disk(s,(side*(.031+.025*i),.281+i*.045,-.201),.005,gold)
            if name=='DevilWaistcoat':
                seam(s,[(side*.046,.35,-.201),(side*.118,.502,-.222),(side*.080,.593,-.189)],'bb9058',.004)
                for i in range(4):disk(s,(side*.055,.204+i*.041,-.178),.008,gold)
            if name=='TrollVest':
                for i in range(12):
                    z=i/12
                    px=side*(.09+.16*z)
                    y=.517-.086*z
                    s.pipe([(px,y,-.19),(px-.017*side,y-.08,-.258),(px-.027*side,y-.126-.054*rng.random(),-.264)],[.018,.016,.002],rng.choice(['83724c','b59d66','60533d']),4,6)
        if name in ['Crossbelts','RomanCuirass','HorseCuirass']:
            disk(s,(0,.306,-.221),.041,gold)
            disk(s,(0,.306,-.227),.033,'544838')
            for j in range(8):
                a=j*tau/8
                s.pipe([(0,.306,-.232),(.03*sin(a),.306+.03*cos(a),-.234)],[.007,.001],gold,3,5)
    elif name=='TrollFace':
        # Creased cheeks, heavy eyelids, warts, curled sideburns and beard.
        for side in [-1,1]:
            for j in range(7):
                t=j/6
                seam(s,[(side*.041,.117-t*.146,-.174),(side*.071,.126-t*.145,-.149),(side*.128,.097-t*.068,-.115)],'5e6849',.0024)
            for j in range(21):
                a=rng.random()*1.28+.25
                s.ball((side*.166*sin(a),rng.uniform(-.085,.118),-.158*cos(a)),(.007,.006,.009),'849174',0,6,4)
            disk(s,(side*.073,.043,-.179),.0031,'fcf8ce',0)
            for j in range(32):
                a=rng.uniform(.03,1.47)
                x=side*.121*sin(a);z=-.153*cos(a);h=rng.uniform(-.155,-.117)
                s.pipe([(x,h,z),(x*1.09,h-.079,z-.024),(x*.88,h-rng.uniform(.10,.185),z-.051)],[.011,.01,.001],rng.choice(['877c66','454942','666a50']),4,5)
    elif name=='DevilHorns':
        for side in [-1,1]:
            for j in range(7):
                s.pipe([(side*.018,.092+j*.002,-.102),(side*.057,.095+j*.005,-.095),(side*.102,.133+j*.003,-.041)],[.003,.006,.001],'5d382c',4,5)
    elif name=='TatteredHem':
        for side in [-1,1]:
            for i in range(13):
                x=side*rng.uniform(.065,.202)
                s.pipe([(x,.055,-.16),(x,-.026,-.185),(x-.042,-rng.uniform(.09,.24),-.183)],[.016,.011,.001],rng.choice(['706e52','544636','655e54']),4,5)
    elif name=='GiftSack':
        for side in [-1,1]:
            seam(s,[(.08+side*.145,.08,.30),(.08+side*.139,.34,.384),(.08+side*.091,.58,.296)],'d4ac71',.005)
        for j in range(9):
            disk(s,(.08,.138+.039*j,.402),.005,'bfa474',4)
    elif name=='PageSleeve':
        for i in range(12):
            a=tau*i/12
            disk(s,(.153*sin(a),-.102,-.148*cos(a)),.006,gold)

def winter(s,name):
    rng=Random(883+sum(map(ord,name)))
    if name in ['WinterCoat','Cape','Mitre','Linen']:
        for side in [-1,1]:
            if name=='Mitre':
                for j in range(7):
                    disk(s,(side*.035,.177+j*.032,-.143+.008*j),.006,'c89c49')
                continue
            if name=='WinterCoat':
                for j in range(6):disk(s,(side*.073,.194+j*.053,-.284+.011*j),.012,'bd8753')
                for j in range(39):
                    a=side*pi*j/39
                    s.ball((.298*sin(a),.005+rng.uniform(-.012,.012),.259*cos(a)),(.027,.034,.029),'d6cdb6',0,7,4)
            else:
                for j in range(22):
                    h=.093+j*.022
                    x=side*(.079+.004*sin(j*.9))
                    s.pipe([(x-.009,h,-.178),(x+.009,h+.008,-.184)],.002,'cead65',3,4)
    elif name=='WinterBeard':
        for j in range(116):
            a=rng.uniform(-1.25,1.25)
            h=rng.uniform(-.109,-.04);d=rng.uniform(.118,.285)-.034*abs(a)
            s.pipe([(.10*sin(a)*(1-.28*t)+.009*sin(t*10+j),h-d*t,-.135*cos(a)-.051*sin(t*pi*.84)+.008*sin(j+t*7)) for t in [0,.24,.5,.82,1]],[.004,.005,.003,.002,.0003],rng.choice(['efe6d6','f1ebe4','bcb7ae']),0,4)
    elif name=='PineImp':
        for side in [-1,1]:
            for j in range(22):
                x=side*rng.uniform(.041,.109)
                y=rng.uniform(-.102,-.059)
                s.pipe([(x,y,-.187),(x+side*.08,y-.011,-.207),(x+side*.167,y+.011*sin(j),-.169)],[.002,.001,.0003],'cdc093',0,4)
            for j in range(9):
                x=side*rng.uniform(.03,.117)
                s.ball((x,-.068+.012*sin(j),-.197+.21*abs(x)),(.005,.005,.004),'595539',0,6,3)
    elif name.startswith('CoalHat'):
        for j in range(17):
            a=rng.uniform(-.68,.68)
            y=rng.uniform(.173,.192)
            s.pipe([(.271*sin(a),y,.264*cos(a)),(.272*sin(a),y-.022,.269*cos(a)),(.269*sin(a),y-rng.uniform(.03,.081),.272*cos(a))],[.006,.004,.0005],'bdcdd1',5,4)
    elif name=='RibbedLantern':
        for i in range(9):
            a=i*.697
            s.pipe([(.052*sin(a),.236,.054*cos(a)),(.098*sin(a),.266,.093*cos(a)),(.158*sin(a),.242,.135*cos(a))],[.012,.008,.002],'70582e',4,5)
    elif name=='Sleigh':
        for side in [-1,1]:
            for j in range(11):
                z=-.59+j*.115
                for direction in [-1,1]:
                    s.pipe([(side*.561,.408,z),(side*.562,.44,z+.028*direction),(side*.56,.45,z+.039*direction)],[.008,.004,.001],'c49959',3,5)
    elif name.startswith('Flight'):
        side=-1 if name.endswith('L') else 1
        for row in range(3):
            for i in range(13):
                u=i/12
                t=1-row*.23
                x=(.29+.637*u)*t
                y=(.48-.31*u-.83*u*u)*t
                vertices=[]
                for j in range(6):
                    f=j/5;w=.064*sin(f*pi)**.75+.002
                    center=(side*x*f,y*f+.213*sin(f*pi),.044+.031*row-.126*u*f)
                    vertices.append([s.point((center[0]+side*w*k*(.27-.85*u),center[1]+w*k,center[2]+.014*(1-abs(k))),tint('e5ded1',.78+.21*f-.067*abs(k)),0) for k in [-1,0,1]])
                for a,b in zip(vertices,vertices[1:]):
                    for k in range(2):
                        face=(a[k],a[k+1],b[k+1],b[k])
                        s.faces.extend([face,tuple(reversed(face))])
