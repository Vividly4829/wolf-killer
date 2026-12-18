"""Recovery bed, timber cladding details, and forest sculptures for Wolf Island."""
import sys, json, struct, math, random
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy, Sculpt, empty, write, sin, cos, pi, tau, tint, ROOT, Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(8526)
root=empty('Cabin')
def rounded(s,x,y,z,w,h,d,col,roundness=.11,tag=0,n=24):
    def power(v):
        return math.copysign(abs(v)**roundness,v)
    rings=[]
    for j in range(7):
        a=(j/6-.5)*(pi-.004)
        rings.append([s.point((x+w*.5*power(cos(a))*power(sin(t)),y+h*.5*power(sin(a)),z-d*.5*power(cos(a))*power(cos(t))),tint(col,.92+.08*j/6),tag) for t in [(i+.5)*tau/n for i in range(n)]])
    s.skin(rings)
s=Sculpt()
for side in [-1,1]:
    rounded(s,side*1.021,.354,0,.113,.37,1.19,'604432',.13,4)
    rounded(s,0,.315,side*.53,2,.181,.122,'53382a',.13,4)
    rounded(s,side*1.026,.569 if side>0 else .348,0,.08,.9 if side>0 else .42,1.193,'765138',.13,4)
    height=1.056 if side>0 else .595
    rounded(s,side*1.023,height,0,.121,.065,1.263,'493227',.16,4)
    for z in [-.551,.551]:
        s.loft([(0,.06,.058,side*1.024,z),(.06,.067,.067,side*1.024,z),(.14,.042,.042,side*1.024,z),(.22,.055,.055,side*1.024,z),(.25,.069,.069,side*1.024,z),(height+.013,.061,.061,side*1.024,z)],'614431',4,12)
        s.ball((side*1.024,height+.059,z),(.065,.062,.065),'634532',4,12,6)
        for j in range(2):s.ball((side*.993,.29+j*.084,z*1.111),(.015,.014,.006),'af8760',3)
    for k in range(8):rounded(s,side*1.017,height-.154,-.455+.13*k,.093,.222,.117,'876245',.19,4,n=12)
rounded(s,0,.5,0,1.977,.241,1.111,'dcd0ae',.13)
rounded(s,.696,.677,-.013,.433,.173,.825,'dbd5c1',.41,1,40)
for height in [.446,.581]:
    rounded(s,0,height,0,1.981,.011,1.128,'baa888',.13,n=40)
# Quilted wool draped over the bed edges. Stitches, seams and sag are part of the silhouette.
grid=[]
for j in range(53):
    z=(j-26)*.025
    drop=max(0,abs(z)-.51)
    edge=math.copysign(min(abs(z),.513)+.084*math.tanh(drop*22),z)
    row=[]
    for i in range(59):
        x=-.977+i*.025
        loft=.012*sin(x*13+z*.98)**2+.018*sin(z*16)**2+.003*cos(x*99+z*9)
        y=.648+loft-(drop*3.2)**1.65+.038*math.exp(-((54-i)/3)**2)
        col='b29a70' if i in [5,6,10,13,51,52] or j in [4,48] else '455f60'
        row.append(s.point((x+.008*sin(z*13),y,edge+.007*sin(x*25+z*8)),tint(col,.81+7*loft),1))
    if grid:
        for i in range(58):
            s.faces.append((grid[-1][i],row[i],row[i+1],grid[-1][i+1]))
    grid.append(row)
for i in range(30):
    x=-.96+i*.048
    for side in [-1,1]:
        s.pipe([(x,.405,.591*side),(x+.011,.368,.591*side),(x+.008,.351,.59*side)],[.005,.005,.002],'b29a70',1,4)
s.finish('Mattress',root)
# Each exposed weatherboard receives a small rolled drip edge and copper fastenings.
b=(ROOT/'assets/tower-house.glb').read_bytes()
end=20+struct.unpack_from('<I',b,12)[0]
g=json.loads(b[20:end])
def attr(i,fmt):
    a=g['accessors'][i]
    d=g['bufferViews'][a['bufferView']]
    offset=end+8+d.get('byteOffset',0)+a.get('byteOffset',0)
    return list(struct.iter_unpack('<'+fmt,b[offset:offset+d['byteLength']]))
points=attr(0,'fff')
normals=attr(1,'fff')
colors=attr(2,'ffff')
s=Sculpt()
edges=set()
for i in range(0,len(points)-2,3):
    if abs(colors[i][0]-.78)>.007 or abs(normals[i][1])>.04:continue
    n=Vector(normals[i])
    if n.length<.9:continue
    p=[Vector(v) for v in points[i:i+3]]
    if not .061<max(v.y for v in p)-min(v.y for v in p)<.24:continue
    a,c=sorted(p,key=lambda v:v.y)[:2]
    if abs(a.y-c.y)>.001 or (c-a).length<.35:continue
    if a.y<3.56: continue
    key=tuple(round(v,2) for v in (a+c)*.5)
    if key in edges:continue
    edges.add(key)
    axis=(c-a).normalized()
    s.pipe([a+n*.003,c+n*.003],.005,'afa99b',0,4)
    for pt in (a+axis*.079,c-axis*.079):
        pt=pt+n*.006+Vector((0,.029,0))
        s.pipe([pt-n*.007,pt+n*.002],.0048,'776756',3,6)
print('Rolled weatherboards',len(edges))
if edges:s.finish('ClapboardLips',root)

# Original island woodland creature with chin whiskers and a crown of shelf fungi.
s=Sculpt()
s.loft([(.297,.19,.18),(.397,.24,.22),(.52,.174,.158),(.647,.16,.154),(.75,.176,.167),(.88,.147,.156),(.91,.165,.145),(1.12,.205,.179),(1.29,.199,.199)],'536838',0,26,.13)
for i in range(20):
    a=tau*i/20
    s.pipe([(.19*sin(a),.36,.177*cos(a)),(.168*sin(a+.38),.614,.163*cos(a+.38)),(.147*sin(a+.62),.83,.153*cos(a+.62)),(.202*sin(a+.21),1.169,.191*cos(a+.21))],[.046,.038,.034,.039],random.choice(['827049','756342','4e5432','5f683a']),4,6)
for i in range(96):
    a=i*2.39996
    y=.39+random.random()*.76
    d=.172+.035*cos((y-.38)*7)
    s.pipe([(d*sin(a),y,d*cos(a)),((d+.035)*sin(a+.16),y+.074,(d+.035)*cos(a+.16)),((d+.038)*sin(a+.236),y+.133,(d+.038)*cos(a+.236))],[.009,.013,.002],random.choice(['655736','9a805f','4e5639']),4,5)
s.finish('Briar',root)
s=Sculpt()
s.loft([(1.167,.075,.08),(1.21,.188,.195),(1.332,.245,.203),(1.46,.296,.24),(1.577,.279,.231),(1.685,.235,.22),(1.757,.12,.122)],'77834b',0,24,.075)
for i in range(35):
    a=i*tau/35
    x,z=.246*sin(a),.199*cos(a)
    s.pipe([(x,1.515,z),(x*1.06,1.357,z*1.16),(x*.74,1.12+.075*sin(7*a),z*1.34)],[.026,.022,.001],random.choice(['575238','46593c','a89b71','706647']),0,6)
for i in range(10):
    a=tau*i/10
    x,z=.16*sin(a),.154*cos(a)
    y=1.6+.07*sin(i*3)
    s.loft([(y,.049,.044,x,z),(y+.041,.154,.14,x,z),(y+.065,.16,.138,x,z),(y+.107,.121,.11,x,z),(y+.14,.049,.049,x,z)],random.choice(['978344','976738','b59555','6b6638']),0,14,.1)
for side in [-1,1]:
    s.pipe([(side*.117,1.532,.121),(side*.171,1.61,.217),(side*.089,1.543,.24)],[.087,.049,.014],'5f5c37')
for j in range(68):
    a=j*2.39996;h=1.615+random.uniform(.0,.079)
    s.pipe([(.176*sin(a),h,.147*cos(a)),(.252*sin(a+.12),h+.09,.252*cos(a+.12)),(.302*sin(a+.24),h+.154*random.random(),.306*cos(a+.24))],[.007,.017,.001],random.choice(['8b8741','5f743e','796b38']),4,5)
s.finish('Bramble',root)
s=Sculpt()
s.pipe([(0,0,0),(.019,-.13,.018),(-.008,-.237,-.02),(0,-.37,0)],[.095,.103,.066,.091],'615234',4,14)
for i in range(7):
    a=tau*i/7
    s.pipe([(.046*sin(a),-.24,.063*cos(a)),(.061*sin(a),-.34,.087*cos(a)),(.106*sin(a),-.394,.119*cos(a))],[.032,.039,.012],'7a6943',4,6)
s.finish('RootFoot',root)
s=Sculpt()
s.ball((0,0,0),(.031,.031,.021),'9bca7b',3,14,7)
s.finish('FaeEye',root)
write('interior')
