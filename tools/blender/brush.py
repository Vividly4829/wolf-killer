"""A shared sprig of woody ground cover, in the island brush's unit box."""
import math, random, sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from sculpt import bpy, Sculpt, Vector, tint, sin, cos, tau, write
bpy.ops.wm.read_factory_settings(use_empty=True)
s=Sculpt()
rng=random.Random(3972)
origin=Vector((0,-1.12,0))
for stem in range(7):
    a=stem*2.39996
    radial=Vector((cos(a),0,sin(a)))
    tangent=Vector((-sin(a),0,cos(a)))
    u=stem/6
    tip=radial*(u*.72)+Vector((0,.89-u*.78,0))
    bend=origin.lerp(tip,.45)+radial*.13
    s.pipe([origin,bend,tip],[.042,.03,.011],'806242',0,3)
    for j in range(6):
        point=bend.lerp(tip,j*.19)
        side=1 if j%2 else -1
        axis=(radial*.35+side*tangent*.72+Vector((0,.29+j*.125,0))).normalized()
        end=point+axis*rng.uniform(.37,.59)
        across=Vector((axis.z,.32,-axis.x)).normalized()*.167
        mid=point.lerp(end,.49)
        shade=rng.uniform(.77,1.0)
        colour=rng.choice(['799242','7e9c43','94ac54','719247'])
        q=[s.point(p,tint(colour,c*shade),0) for p,c in [(point,.51),(mid-across,.87),(mid+Vector((0,.079,0)),1.02),(mid+across,1.0),(end,1.12)]]
        s.faces.extend([(q[0],q[1],q[2]),(q[2],q[1],q[4]),(q[2],q[4],q[3]),(q[0],q[2],q[3])])
s.finish('Vaccinium')
write('brush')
