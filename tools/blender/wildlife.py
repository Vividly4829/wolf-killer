"""Author the articulated island wildlife. Godot metres; +Z is the muzzle.

The meshes contain anatomical contour lofts, individual overlapping feathers,
short tapered coat fibres, sculpted paws, eyelids and facial details. All static
detail is merged per joint: there are no runtime hair/feather objects.
"""
import sys, math, random
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import bpy
from mathutils import Vector
from sculpt import Sculpt, empty, tint, write, axis, OUT
from barding import harness,mouth
from fauna import bind,fur_map
from math import sin,cos,pi,tau

R=random.Random(80419)

def reset():
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for mesh in list(bpy.data.meshes):
        if mesh.users==0:bpy.data.meshes.remove(mesh)

def smooth_contours(rows,steps=3):
    result=[]
    for i in range(len(rows)-1):
        a,b,c,d=rows[max(0,i-1)],rows[i],rows[i+1],rows[min(len(rows)-1,i+2)]
        for j in range(steps):
            t=j/steps
            row=[.5*(2*b[k]+(-a[k]+c[k])*t+(2*a[k]-5*b[k]+4*c[k]-d[k])*t*t+(-a[k]+3*b[k]-3*c[k]+d[k])*t*t*t) for k in range(len(b))]
            row[1]=max(.003,row[1]);row[2]=max(.003,row[2]);result.append(row)
    return result+[rows[-1]]

def hull(s, rows, color, n=24, fibres=0, hair=.025):
    """Continuous cross-sections along the spine; rows z, width, height, y."""
    rows=smooth_contours(rows)
    rings=[]
    for j,(z,rx,ry,y) in enumerate(rows):
        ring=[]
        for i in range(n):
            a=tau*i/n; ripple=1+.012*sin(5*a+j*.65)
            shade=.94+.08*cos(a)+.025*sin(9*a+j)
            ring.append(s.point((sin(a)*rx*ripple,y+cos(a)*ry*ripple,z),tint(color,shade),0))
        rings.append(ring)
    s.skin(rings)
    fur=Sculpt()
    fur.normals=[]
    for i in range(fibres):
        z=R.uniform(rows[0][0]+.015,rows[-1][0]-.015)
        for j in range(len(rows)-1):
            if rows[j][0]<=z<=rows[j+1][0]:break
        t=(z-rows[j][0])/(rows[j+1][0]-rows[j][0]); row=[rows[j][k]*(1-t)+rows[j+1][k]*t for k in range(4)]
        a=R.uniform(-pi,pi); normal=Vector((sin(a),cos(a),0))
        p=Vector((sin(a)*row[1],row[3]+cos(a)*row[2],z))
        flow=Vector((sin(a)*.22,-.4,-.8)); flow=(flow-normal*flow.dot(normal)).normalized()
        tangent=normal.cross(flow).normalized(); width=hair*R.uniform(.16,.29)
        tip=p+flow*hair*R.uniform(.7,1.3)+normal*hair*.15
        col=tint(color,R.uniform(.94,1.05)); ids=[fur.point(p-tangent*width,col,0),fur.point(p+tangent*width,col,0),fur.point(tip,tint(color,R.uniform(.98,1.09)),0)]
        fur.normals.extend([axis(normal)]*3);fur.faces.append((ids[1],ids[0],ids[2]))
    if fibres:s.fibres=fur

def finish(s,name,parent):
    obj=s.finish(name,parent)
    if hasattr(s,'fibres'):
        fuzz=s.fibres.finish(name+'Fibres',parent)
        fuzz.data.normals_split_custom_set_from_vertices(s.fibres.normals)
    return obj

def leaf(s,a,b,width,color,thickness=.012,n=7,normal=(0,0,1)):
    """A cupped tapered ear or feather, with a gently lifted centre ridge."""
    a,b=Vector(a),Vector(b); d=b-a
    normal=Vector(normal).normalized();side=d.cross(normal).normalized()
    if side.length<.1:side=Vector((1,0,0))
    rings=[]; backs=[]
    for i in range(n+1):
        t=i/n; p=a+d*t; w=width*(sin(pi*t)**.65+.015)
        ring=[];back=[]
        for k in [-1,0,1]:
            point=p+side*w*k+normal*thickness*(1-abs(k))*sin(pi*t)
            ring.append(s.point(point,tint(color,1-.10*abs(k)),0))
            back.append(s.point(point-normal*.003,tint(color,.94-.10*abs(k)),0))
        rings.append(ring);backs.append(back)
    for i in range(n):
        for j in range(2):
            s.faces.append((rings[i][j],rings[i][j+1],rings[i+1][j+1],rings[i+1][j]))
            s.faces.append((backs[i][j],backs[i+1][j],backs[i+1][j+1],backs[i][j+1]))

def eyes(s,half,y,z,size,color='382819'):
    for side in [-1,1]:
        s.ball((side*half,y,z),(size*1.05,size*.82,size*.62),'221b17',n=16,m=8)
        s.ball((side*(half+.003),y+.002,z+size*.43),(size*.72,size*.64,size*.26),color,n=14,m=7)
        s.ball((side*(half+.005),y+.003,z+size*.62),(size*.38,size*.55,size*.10),'080b0b',n=12,m=6)
        s.ball((side*(half-.20*size),y+size*.27,z+size*.72),(size*.15,size*.15,size*.07),'f9ffff',n=8,m=4)
        s.pipe([(side*(half-size*.95),y+size*.3,z),(side*half,y+size*.82,z+size*.22),(side*(half+size*.9),y+size*.23,z)],size*.10,'47392e',n=6)

def ear(parent,name,p,height,width,coat,inside,lean=0):
    joint=empty(name,p,parent); s=Sculpt()
    if height<.18:
        s.ball((lean*.73,height*.49,0),(width*.82,height*.68,.056),coat,n=18,m=10)
        s.ball((lean*.81,height*.55,.038),(width*.57,height*.463,.023),inside,n=16,m=8)
    else:leaf(s,(0,0,0),(lean,height,-height*.09),width,coat,.025)
    if height>=.18:leaf(s,(0,height*.08,.008),(lean*.9,height*.92,-height*.065),width*.61,inside,.035)
    for i in range(9):
        t=(i+1)/11;s.pipe([(lean*t-width*.3*(1-t),height*t,.026),(lean*t+width*.25*(1-t),height*t+.013,.024)],.0025,coat,n=4)
    finish(s,name+'Skin',joint); return joint

def limb(root,code,hip,upper,lower,width,coat,paw_size,claws=False,hoof=False):
    joint=empty('UpperLeg_'+code,hip,root); s=Sculpt()
    s.loft(list(reversed([(0,width*.9,width*.95),(-upper*.22,width,width),(-upper*.6,width*.72,width*.78),(-upper,width*.52,width*.56)])),coat,n=18,ripple=.025)
    finish(s,'UpperMuscle_'+code,joint)
    lower_joint=empty('LowerLeg_'+code,(0,-upper,0),joint); s=Sculpt()
    s.loft(list(reversed([(0,width*.54,width*.58),(-lower*.35,width*.47,width*.50),(-lower*.8,width*.32,width*.36),(-lower,width*.40,width*.45)])),coat,n=14,ripple=.025)
    finish(s,'LowerTendon_'+code,lower_joint)
    foot=empty('Paw_'+code,(0,-lower,0),lower_joint); s=Sculpt()
    x,y,z=paw_size
    hull(s,[(-z*.6,x*.65,y*.65,y*.7),(-z*.25,x,y,y),(z*.5,x*.94,y*.72,y*.8),(z,x*.55,y*.33,y*.45)],'3b3028' if hoof else coat,n=20)
    if claws:
        # Fuse a broad carpus and heel into the metapodials before skinning.
        finish(s,'FoundationFoot_'+code,foot)
        s=Sculpt()
        s.loft([(t*lower,rx,rz) for t,rx,rz in [(-.86,.115,.117),(-.64,.132,.146),(-.29,.151,.154),(.04,.158,.174),(.44,.183,.205),(.86,.204,.229),(1.23,.215,.226)]],coat,n=22)
        finish(s,'FoundationCarpus_'+code,lower_joint)
        s=Sculpt()
        for i in range(5):
            u=(i-2)/2
            tx=u*x*.77
            tip=z*(1.04-.17*u*u)
            s.ball((tx,.067,tip-.074),(.049,.061,.092),coat,n=14,m=8)
            s.pipe([(tx,.078,tip-.025),(tx,.076,tip+.018),(tx,.056,tip+.056),(tx,.019,tip+.074)],[.024,.019,.011,.001],'30251c',n=9)
    elif hoof:
        s.pipe([(0,y*1.9,z*.2),(0,y*.8,z*.94),(0,.01,z*.98)],.009,'171817',n=6)
        for side in [-1,1]:s.ball((side*x*.58,y*.65,-z*.56),(x*.18,y*.35,z*.15),'292623')
    else:
        for toe in range(4):
            tx=(toe-1.5)*x*.43
            s.ball((tx,y*.65,z*.65),(x*.24,y*.6,z*.32),coat,n=10,m=5)
            if claws:s.pipe([(tx,y*.8,z*.78),(tx,y*.5,z*1.14),(tx,.025,z*1.25)],[x*.09,x*.05,.002],'41392f',n=6)
            elif toe<3:s.pipe([(tx+x*.2,y*1.22,z*.48),(tx+x*.2,y*.8,z*.91)],.003,'574a3e',n=4)
    finish(s,'PawDetail_'+code,foot)

def rabbit(were=False):
    reset(); root=empty('Creature'); body=empty('Spine',(0,0,0),root)
    coat='493c3c' if were else '8d7c66'; cream='c6b6a0' if were else 'd9ceba'; s=Sculpt()
    hull(s,[(-.52,.03,.035,.36),(-.44,.24,.25,.38),(-.24,.35,.34,.40),(.03,.30,.29,.39),(.23,.24,.25,.42),(.38,.14,.16,.48)],coat,28,1150,.029)
    # Haunch contour and cream underside are integrated into the body mesh.
    s.ball((0,.25,-.05),(.245,.10,.34),cream,n=20,m=9)
    finish(s,'RabbitCoat',body)
    head=empty('Head',(0,.57,.43),body); s=Sculpt()
    hull(s,[(-.19,.10,.12,0),(-.10,.21,.21,0),(.07,.21,.20,0),(.19,.14,.12,-.05),(.28,.065,.06,-.065)],coat,26,450,.016)
    for side in [-1,1]:s.ball((side*.055,-.075,.224),(.075,.06,.055),cream,n=16,m=8)
    s.ball((0,-.045,.284),(.037,.027,.018),'6b4848',n=14,m=7)
    eyes(s,.168,.064,.135,.037,'bd2436' if were else '3e2817')
    s.pipe([(0,-.065,.29),(0,-.103,.265)],.004,'332622',n=5)
    for side in [-1,1]:
        for i in range(5):s.pipe([(side*.045,-.08,.265),(side*.18,-.075+(i-2)*.015,.26),(side*.28,-.07+(i-2)*.024,.23)],.0018,cream,n=4)
        if were:
            s.pipe([(side*.067,.111,.156),(side*.125,.112,.133),(side*.178,.093,.112)],[.006,.014,.008],'433329',n=8)
            for i in range(3):s.pipe([(side*(.023+i*.022),-.105,.24),(side*(.023+i*.022),-.158,.25)],[.012,.001],'e4dac0',n=6)
    finish(s,'RabbitFace',head)
    ear(head,'Ear_L',(-.11,.11,-.02),.62,.075,coat,'a87575',-.07)
    ear(head,'Ear_R',(.11,.11,-.02),.59,.075,coat,'a87575',.065)
    for side,letter in [(-1,'L'),(1,'R')]:
        limb(root,letter+'F',(side*.22,.40,.28),.19,.202,.074,coat,(.075,.055,.16),were)
        limb(root,letter+'R',(side*.25,.38,-.28),.17,.20,.13,coat,(.13,.065,.25),were)
    tail=empty('Tail',(0,.39,-.49),body);s=Sculpt();s.ball((0,0,-.025),(.14,.145,.13),cream,n=18,m=10);finish(s,'CottonTail',tail)
    bind('wererabbit' if were else 'rabbit')
    write('wererabbit_detailed' if were else 'rabbit_detailed')

def feather(s,p,length,width,color,angle=0,normal=(0,1,0)):
    x,y,z=p
    leaf(s,(x,y,z),(x+sin(angle)*length,y-length*.18,z-cos(angle)*length),width,color,.004,n=5,normal=normal)
    # The central ridge is geometry in the feather surface, not a bright stick.

def bird(goose=False):
    reset();root=empty('Creature');body=empty('Spine',(0,0,0),root);s=Sculpt();coat='c4c2b5' if goose else '867667'
    contours=[(-.39,.015,.02,.24),(-.28,.15,.115,.25),(-.10,.21,.18,.28),(.13,.18,.16,.28),(.27,.09,.10,.30),(.303,.029,.036,.312)]
    hull(s,contours,coat,28)
    for side in [-1,1]:
        for row in range(8):
            for i in range(10):
                z=.17-i*.047;angle=(row+1)*.15
                j=next(j for j in range(len(contours)-1) if contours[j][0]<=z<=contours[j+1][0])
                t=(z-contours[j][0])/(contours[j+1][0]-contours[j][0]);row_size=[contours[j][k]*(1-t)+contours[j+1][k]*t for k in range(4)]
                x=side*(row_size[1]+.003)*sin(angle);y=row_size[3]+(row_size[2]+.003)*cos(angle)
                feather(s,(x,y,z),.052,.018,['c9c5b7','bab9ad','d0cdbf'][row%3] if goose else ['948b80','81766c','a19586'][row%3],side*.12,(side*sin(angle),cos(angle),0))
    finish(s,'WaterbirdContourFeathers',body)
    neck=empty('Neck',(0,.31,.19),body);s=Sculpt()
    rows=[(0,.075,.07),(.086,.072,.068,0,.031),(.157,.061,.06,0,.076),(.24,.056,.053,0,.065),(.308,.057,.056,0,.049),(.40,.061,.069,0,.06)] if goose else [(0,.08,.07),(.08,.075,.07,0,.025),(.13,.075,.07,0,.03)]
    s.loft(rows,'d7d6c9' if goose else '28523e',n=22,ripple=.012)
    if not goose:s.loft([(.015,.081,.073),(.032,.081,.073)],'eee8d6',n=22)
    finish(s,'NeckFeathers',neck)
    head=empty('Head',(0,.41 if goose else .13,.06 if goose else .03),neck);s=Sculpt()
    hull(s,[(-.08,.028,.04,0),(-.04,.085,.09,0),(.06,.092,.085,0),(.13,.055,.05,-.02)],'e1dfd1' if goose else '275f42',24)
    hull(s,[(.10,.055,.025,-.035),(.17,.062,.023,-.037),(.24,.051,.018,-.042),(.265,.026,.009,-.043)],'d78732' if goose else 'caa543',20)
    s.pipe([(-.045,-.039,.155),(0,-.044,.264),(.045,-.039,.155)],.003,'51402c',n=4)
    for side in [-1,1]:
        s.ball((side*.084,.025,.055),(.012,.014,.012),'151a18',n=12,m=6)
        s.ball((side*.092,.031,.063),(.003,.004,.003),'fffde9',n=8,m=4)
        s.ball((side*.034,-.010,.163),(.006,.003,.009),'65512e',n=8,m=4)
    finish(s,'WaterbirdFace',head)
    for side,letter in [(-1,'L'),(1,'R')]:
        wing=empty('Wing_'+letter,(side*.175,.28,-.03),body);s=Sculpt()
        for row in range(4):
            for i in range(10):
                col=['a7a89e','d1cfc0','8b8f89'][row%3] if goose else ('324c83' if row==1 and i<6 else ['555d58','a4a59a','3b443f'][row%3])
                feather(s,(side*(row*.009),.055-row*.027,.17-i*.037),.14+(3-row)*.015,.024,col,side*.12,(side,.24,0))
        for i in range(9):
            q=.115-i*.021
            a=(side*.025,q,.087)
            b=(side*.012,q-.048,-.274+i*.013)
            leaf(s,a,b,.027,'797972' if goose else ('234779' if 3<=i<6 else '39322e'),.004,n=7,normal=(side,0,0))
            s.pipe([(a[0]+side*.004,a[1],a[2]),b],[.0016,.0003],'c1ac8b',n=4)
        finish(s,'LayeredWing_'+letter,wing)
        leg=empty('UpperLeg_'+letter+'F',(side*.075,.17,.015),root);s=Sculpt()
        s.pipe([(0,0,0),(0,-.075,-.015),(0,-.12,.015)],[.011,.010,.008],'b66e30',n=8)
        for toe in [-1,0,1]:
            s.pipe([(0,-.12,.015),(toe*.031,-.14,.08),(toe*.041,-.14,.115)],[.009,.007,.004],'c58a3d',n=7)
        for side_toe in [-1,1]:
            a=s.point((0,-.135,.025),tint('bb8036'),0);b=s.point((side_toe*.04,-.142,.103),tint('ce9248'),0);c=s.point((0,-.142,.105),tint('ce9248'),0);s.faces.extend([(a,b,c),(c,b,a)])
        finish(s,'WebbedFoot_'+letter,leg)
    tail=empty('Tail',(0,.28,-.30),body);s=Sculpt()
    for i in range(9):feather(s,((i-4)*.021,0,0),.15,.019,'e1ddcd' if goose else '3d4845',(i-4)*.045)
    finish(s,'TailFan',tail);bind('goose' if goose else 'duck');write('goose_detailed' if goose else 'duck_detailed')

def antlers(s,side):
    horn='ad9575'
    s.pipe([(side*.18,.15,-.04),(side*.40,.28,-.02),(side*.68,.42,-.07),(side*.95,.46,-.10)],[.065,.07,.065,.045],horn,n=12)
    # Irregular solid palmate fan instead of a flattened oval.
    center=Vector((side*.68,.42,-.06)); rim=[]
    for i in range(11):
        a=-.23+i*pi/10;rim.append(Vector((side*(.68+.504*sin(a)),.43+.20*sin(a)+.045*cos(3*a),-.06+.39*cos(a))))
    for face_side in [-1,1]:
        c=s.point(center+Vector((0,face_side*.012,0)),tint(horn,.9),0)
        ids=[s.point(p+Vector((0,face_side*.012,0)),tint(horn,1+.08*sin(i)),0) for i,p in enumerate(rim)]
        for i in range(len(ids)-1):s.faces.append((c,ids[i],ids[i+1]) if side*face_side>0 else (ids[i+1],ids[i],c))
    for i,p in enumerate(rim[1:-1]):
        d=Vector((side*(.075+.082*sin(i*.73)),.115+.122*sin(i*1.1)**2,.133*cos(i*.41)))
        s.pipe([center.lerp(p,.58),p,p+d*.64,p+d*1.1+Vector((-side*.04,.036,-.018))],[.018,.042,.024,.002],horn,n=10)
        for j in range(3):
            shift=Vector((side*.021*j,.012,0))
            s.pipe([center+shift,p+shift,p+d*.48],[.004,.005,.001],'937153',n=4)

def polar_armor(parent):
    def mat(name,color,metal,rough):
        m=bpy.data.materials.get(name) or bpy.data.materials.new(name);m.use_nodes=True
        bsdf=m.node_tree.nodes.get('Principled BSDF')
        # Hex swatches are display colours; Blender's Principled input is linear.
        bsdf.inputs['Base Color'].default_value=tuple(c**2.2 for c in tint(color)[:3])+(1,)
        bsdf.inputs['Metallic'].default_value=metal;bsdf.inputs['Roughness'].default_value=rough
        return m
    steel=mat('Tempered blue steel','63513a',.82,.46)
    edge=mat('Polished steel seams','c4954e',.88,.32)
    leather=mat('Worn harness leather','36291f',0,.91)
    bronze=mat('Harness brass','9c8053',.72,.43)
    parts=[]
    def piece(s,name,material):
        obj=finish(s,name,None);obj.data.materials.clear();obj.data.materials.append(material);parts.append(obj)
    def contour(theta,z,offset=0):
        shoulder=max(0,min(1,(z+.8)/1.6))
        return ((.53+offset)*sin(theta),.94+.13*shoulder+(.56+offset)*cos(theta),z)
    # Each lamellar band is an actual curved shell around the ribs and spine.
    # Four overlapping sections leave the shoulder joint and head exposed.
    for band in range(4):
        center=-.73+band*.40;s=Sculpt();layers=[]
        for offset in [0,.029]:
            grid=[]
            for z in [center-.205,center+.205]:
                grid.append([s.point(contour(-2.00+i*4.00/32,z,offset),tint('637582'),0) for i in range(33)])
            layers.append(grid)
        for layer,grid in enumerate(layers):
            for i in range(32):
                face=(grid[0][i],grid[0][i+1],grid[1][i+1],grid[1][i]);s.faces.append(face if layer else tuple(reversed(face)))
        for edge_index in [0,1]:
            for i in range(32):s.faces.append((layers[0][edge_index][i],layers[1][edge_index][i],layers[1][edge_index][i+1],layers[0][edge_index][i+1]))
        for i in [0,32]:s.faces.append((layers[0][0][i],layers[0][1][i],layers[1][1][i],layers[1][0][i]))
        piece(s,'CurvedLamellarBand',steel)
        s=Sculpt()
        for z in [center-.193,center+.193]:
            s.pipe([contour(-2+i*4/40,z,.034) for i in range(41)],.008,'81929c',n=6)
            for i in range(9):
                q=contour(-1.86+i*3.72/8,z,.040);s.ball(q,(.013,.013,.013),'81929c',n=8,m=5)
        for a in [-2,2]:s.pipe([contour(a,center-.20,.033),contour(a,center+.20,.033)],.009,'81929c',n=6)
        piece(s,'RolledEdgesAndRivets',edge)
        # Raised hammered ridge down each band, a fine crease rather than a cube.
        s=Sculpt();s.pipe([contour(0,center-.18,.035),contour(0,center,.053),contour(0,center+.18,.035)],[.013,.016,.013],'81929c',n=8)
        piece(s,'HammeredSpineRidge',steel)
    for z in [-.57,.56]:
        s=Sculpt()
        # The lower girth follows the belly; separate little leather slots remain visible.
        for dz in [-.018,0,.018]:s.pipe([contour(i*tau/48,z+dz,.018) for i in range(49)],.018,'36291f',n=6)
        piece(s,'LeatherGirth',leather)
        s=Sculpt()
        for side in [-1,1]:
            p=(side*.55,.77,z)
            s.pipe([(p[0],p[1]-.047,p[2]-.042),(p[0],p[1]+.047,p[2]-.042),(p[0],p[1]+.047,p[2]+.042),(p[0],p[1]-.047,p[2]+.042),(p[0],p[1]-.047,p[2]-.042)],.009,'9c8053',n=6)
            s.pipe([(p[0]+side*.003,p[1],p[2]-.042),(p[0]+side*.003,p[1],p[2]+.042)],.005,'9c8053',n=6)
        piece(s,'BrassGirthBuckles',bronze)
    s=Sculpt()
    # Small arched breast guard, conforming to the chest instead of a front box.
    rows=[]
    for y,width,z in [(.54,.24,.91),(.64,.35,.98),(.88,.36,1.02),(1.02,.25,1.04)]:
        row=[]
        for i in range(17):
            x=(i/16-.5)*2*width;row.append(s.point((x,y,z-.15*(x/width)**2),tint('637582'),0))
        rows.append(row)
    for a,b in zip(rows,rows[1:]):
        for i in range(16):s.faces.append((a[i],a[i+1],b[i+1],b[i]))
    piece(s,'ArchedBreastGuard',steel)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts:obj.select_set(True)
    bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
    obj=bpy.context.object;obj.name='ArticulatedSteelBarding';obj.parent=parent
    # Consistent outward normals on both curved shells and stitched edges.
    import bmesh
    bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(obj.data);bm.free()


def mammal(kind):
    reset();root=empty('Creature');body=empty('Spine',(0,0,0),root)
    moose=kind=='moose';polar=kind=='polar_bear';cat=kind.startswith('cat')
    coat='675544' if moose else 'eee9d7' if polar else '9e927d' if cat and kind=='cat_silver' else '343937' if cat else '584434'
    dark='47382e' if moose else 'b9bdad' if polar else '393b35' if cat else '322c28'
    if moose: rows=[(-1.12,.06,.09,1.53),(-.95,.36,.43,1.50),(-.55,.53,.54,1.52),(.05,.52,.58,1.59),(.45,.44,.62,1.72),(.77,.29,.40,1.72)]
    elif cat:rows=[(-1.22,.06,.08,1.24),(-.95,.42,.52,1.27),(-.35,.53,.55,1.28),(.20,.54,.60,1.35),(.61,.46,.58,1.43),(.85,.28,.36,1.50)]
    else:rows=[(-1.06,.06,.08,.91),(-.86,.43,.45,.89),(-.43,.53,.53,.92),(.15,.51,.57,1.0),(.49,.43,.50,1.12),(.79,.30,.31,1.12)]
    s=Sculpt();hull(s,rows,coat,32,1700 if not moose else 1400,.045 if cat else .036)
    if cat:
        # Tabby flank stripes follow the rib cage and remain baked in the mesh.
        for i in range(14):
            a=i*tau/14;s.pipe([(cos(a)*.33,1.53+sin(a)*.35,.59),(cos(a)*.50,1.44+sin(a)*.42,.57)],[.034,.003],'b9b29f' if kind=='cat_silver' else '636b66',n=5)
    finish(s,'SculptedCoat',body)
    head_at=(0,1.85,1.05) if moose else (0,1.96,.72) if cat else (0,1.12,.90)
    head=empty('Head',head_at,body);s=Sculpt()
    if moose:
        hull(s,[(-.35,.12,.22,-.02),(-.16,.27,.38,0),(.10,.26,.30,.03),(.35,.25,.24,-.04),(.59,.27,.21,-.12),(.72,.19,.11,-.15)],coat,28,600,.025)
        for side in [-1,1]:
            s.pipe([(side*.136,-.224,.665),(side*.229,-.181,.688),(side*.25,-.089,.569)],[.007,.012,.005],'9a806a',n=7)
            antlers(s,side)
        s.pipe([(-.20,-.27,.54),(0,-.29,.66),(.20,-.27,.54)],.012,'35291f',n=6)
    elif cat:
        hull(s,[(-.36,.08,.12,0),(-.24,.36,.34,.02),(.03,.48,.40,0),(.23,.40,.30,-.08),(.36,.21,.16,-.16)],coat,30,700,.029)
        for side in [-1,1]:
            s.ball((side*.14,-.20,.34),(.18,.13,.12),'cfc8b4' if kind=='cat_silver' else '9b9e93',n=18,m=9)
            for i in range(5):s.pipe([(side*.15,-.20,.45),(side*.42,-.18+(i-2)*.045,.47),(side*.75,-.16+(i-2)*.075,.43)],.003,'d6d2bb',n=4)
            for i in range(3):s.pipe([(side*(.04+i*.07),.30,.19),(side*(.10+i*.08),.17,.32)],.016,dark,n=5)
        eyes(s,.24,.012,.34,.083,'a6b568');s.ball((0,-.15,.47),(.075,.048,.032),'6f4e47',n=16,m=7)
        s.pipe([(0,-.19,.48),(0,-.25,.44)],.010,'231f1c',n=5)
    else:
        hull(s,[(-.30,.10,.13,0),(-.16,.27,.29,.01),(.03,.326,.321,.012),(.156,.286,.272,.002),(.243,.227,.196,-.032),(.312,.193,.162,-.063),(.432,.165,.155,-.091),(.586 if polar else .516,.147,.13,-.099),(.65 if polar else .56,.113,.091,-.103)],coat,28,650,.026)
        s.ball((0,-.085,.66 if polar else .57),(.117,.077,.062),'19201f',n=20,m=10)
        for side in [-1,1]:s.ball((side*.051,-.078,.710 if polar else .620),(.034,.021,.013),'080c0c',n=12,m=6)
        s.pipe([(-.13,-.19,.38),(0,-.205,.60 if polar else .52),(.13,-.19,.38)],.006,dark,n=5)
    finish(s,'FaceAnatomy',head)
    if moose:
        for side,letter in [(-1,'L'),(1,'R')]:ear(head,'Ear_'+letter,(side*.217,.12,-.072),.36,.132,coat,'a08972',side*.27)
    elif cat:
        for side,letter in [(-1,'L'),(1,'R')]:
            ear(head,'Ear_'+letter,(side*.27,.23,-.05),.46,.16,coat,'9c7570',side*.16)
            e=Sculpt();e.pipe([(0,.42,0),(side*.035,.61,-.02)],[.023,.001],dark,n=5);finish(e,'EarTuft_'+letter,bpy.data.objects['Ear_'+letter])
    else:
        for side,letter in [(-1,'L'),(1,'R')]:ear(head,'Ear_'+letter,(side*.208,.186,-.016),.156,.112,coat,'30211b',side*.058)
    for side,letter in [(-1,'L'),(1,'R')]:
        for front,z in [(False,-.70 if moose else -.63 if not cat else -.86),(True,.64 if moose else .59 if not cat else .56)]:
            if moose:hip=(side*.289,1.35,z);a=.68;b=.66;width=.135;paw=(.135,.07,.18)
            elif cat:hip=(side*.343,1.12,z);a=.53;b=.56;width=.22;paw=(.23,.12,.29)
            else:hip=(side*.291,.83,z);a=.41;b=.398;width=.231;paw=(.169,.112,.244)
            limb(root,letter+('F' if front else 'R'),hip,a,b,width,coat,paw,not moose and not cat,moose)
    tail=empty('Tail',(0,1.38 if cat else 1.54 if moose else .96,-1.05),body);s=Sculpt()
    if cat:
        pts=[(sin(i*.25)*.40,i*.12,-i*.08) for i in range(13)];s.pipe(pts,[.20-.009*i for i in range(13)],coat,n=16)
        for i in [2,5,8,11]:s.ball(pts[i],(.19-i*.008,.095,.15),dark,n=14,m=7)
    else:s.ball((0,-.03,-.04),(.10,.15 if moose else .105,.11),coat,n=18,m=9)
    finish(s,'TailCoat',tail)
    if not moose and not cat:
        mouth(head,polar,coat)
        empty('Blink',(0,.095,.23),head)
    if polar:
        polar_armor(body)
        harness(body,head)
    bind(kind)
    write(kind+'_detailed')

if __name__=='__main__':
    if '--bears' in __import__('sys').argv:
        mammal('bear');mammal('polar_bear')
        raise SystemExit(0)
    fur_map(OUT/'directional_nap.png')
    rabbit();rabbit(True);bird();bird(True)
    for kind in ['moose','bear','polar_bear','cat_silver','cat_black']:mammal(kind)
