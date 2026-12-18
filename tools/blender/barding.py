"""Raised bronze lames and articulated bear dentition, authored in metres."""
from math import sin,cos,pi,tau
from mathutils import Vector
from sculpt import Sculpt,empty,tint
import bpy

def mouth(head,polar,coat):
    end=.66 if polar else .57
    jaw=empty('Jaw',(0,-.188,.172),head)
    upper=Sculpt();lower=Sculpt()
    # Palate, rear throat, jowls and tongue. The mandible rotates at the cheek.
    upper.ball((0,-.223,end-.198),(.141,.044,.211),'241416',n=26,m=9)
    upper.ball((0,-.232,.222),(.154,.116,.114),'231417',n=20,m=10)
    length=end-.172
    lower.ball((0,-.092,length*.52),(.141,.077,length*.53),coat,n=26,m=12)
    lower.ball((0,-.052,length*.54),(.149,.049,length*.52),'241819',n=24,m=10)
    lower.ball((0,-.018,length*.53),(.107,.041,length*.429),'913d45',n=22,m=10)
    lower.pipe([(0,.023,length*.46),(0,.021,length*.63),(0,.01,length*.794)],.004,'542329',n=5)
    for side in [-1,1]:
        for base,depth,z,sign,s in [(.108,-.222,end-.07,-1,upper),(.105,-.03,length-.045,1,lower)]:
            for i in range(5):
                x=side*(base+.012*sin(i*.83))
                d=z-i*.052
                h=sign*(.097 if i==0 and sign<0 else .059 if i==0 else .041)
                r=.029 if not i else .017
                s.pipe([(x,depth,d),(x*1.05,depth+h*.46,d+.003),(x,depth+h*.82,d-.009),(x*.97,depth+h,d-.018)],[r,r*.72,r*.34,.001],'eadbb7',n=10)
            for i in range(3):
                x=side*(.014+.025*i)
                s.pipe([(x,depth,z+.034),(x,depth+.043*sign,z+.031)],[.015,.009],'d8c6a2',n=8)
        upper.pipe([(side*.17,-.171,.286),(side*.15,-.21,end-.13),(side*.11,-.205,end-.025),(0,-.201,end+.002)],[.017,.021,.019,.013],'281c18',n=9)
    upper.finish('Palate',head);lower.finish('Mandible',jaw)

def harness(body,head):
    metal=bpy.data.materials.new('Antique chased bronze')
    metal.use_nodes=True;metal.use_backface_culling=False
    bs=metal.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value=.74
    bs.inputs['Roughness'].default_value=.44
    attr=metal.node_tree.nodes.new('ShaderNodeVertexColor');attr.layer_name='Color'
    metal.node_tree.links.new(attr.outputs['Color'],bs.inputs['Base Color'])
    def mount(s,name,parent):
        obj=s.finish(name,parent)
        obj.data.materials.clear();obj.data.materials.append(metal)
    def plate(s,point,scale):
        # Rolled lip, dark undercut and fluted field. Nested rings form a closed boss.
        loops=[]
        for radius,lift,col in [(1,-.023,'30241b'),(1,.002,'744927'),(.974,.011,'d9bb7d'),(.915,.013,'bb8841'),(.882,.004,'452b1c'),(.85,.009,'855829'),(.76,.019,'9c8154'),(.49,.034,'695637'),(.23,.045,'85704a'),(.01,.049,'a7864a')]:
            row=[]
            for i in range(40):
                a=tau*i/40
                q=point(radius*cos(a),radius*sin(a),scale*(lift+.003*sin(12*a)*radius))
                row.append(s.point(q,tint(col,.89+.11*cos(a*12)),0))
            loops.append(row)
        s.skin(loops)
        for i in range(8):
            a=i*tau/8
            s.ball(point(.796*cos(a),.796*sin(a),scale*.019),(.011*scale,)*3,'e8b963',n=7,m=4)
        for k in range(4):
            pts=[]
            for j in range(12):
                r=.15+.5*j/14;a=k*pi/2+j*.098
                pts.append(point(r*cos(a),r*sin(a),scale*(.055-.038*r)))
            s.pipe(pts,.0037*scale,'a7844c',n=5)
    s=Sculpt()
    for side in [-1,1]:
        for i in range(4):
            for j in range(4):
                def q(u,v,h):
                    a=.246+j*.501+.356*v
                    z=.48-i*.36+.293*u-.075*v
                    rad=.584+.013*(3-i)+.019*j+h
                    return (side*rad*sin(a),1.016+.137*z+rad*cos(a),z)
                plate(s,q,1.05)
        def chest(u,v,h):
            a=.51+u*.59
            return (side*(.474+h)*sin(a),.79+.237*v+.04*u,.57+(.519+h)*cos(a))
        plate(s,chest,.96)
    mount(s,'EmbossedLames',body)
    s=Sculpt()
    for side in [-1,1]:
        def cheek(u,v,h):
            a=1.34-u*.51
            return (side*(.343+h)*sin(a),.028+v*.18+.051*u,(.345+h)*cos(a)-.045)
        plate(s,cheek,.85)
        def brow(u,v,h):
            a=.794+.798*u;b=.45*v+.41
            return (side*(.344+h)*sin(a)*cos(b),(.345+h)*cos(a)*cos(b)+.055,(.343+h)*sin(b)-.047)
        plate(s,brow,.78)
        def boss(u,v,h):
            return (side*(.366+h+.022*u),.061+.104*v,.049-.098*u)
        plate(s,boss,.75)
        s.pipe([(side*.29,-.014,.124),(side*.298,-.12,.045),(side*.251,-.208,-.041),(side*.205,-.232,-.191)],[.043,.055,.039,.022],'80653c',n=10)
    mount(s,'TempleAndBrow',head)
