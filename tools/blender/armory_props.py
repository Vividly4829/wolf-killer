"""Shared foreground reload props. Run in Blender from the game root."""
import bpy,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from sculpt import Sculpt,OUT
from math import tau,sin,cos
bpy.ops.wm.read_factory_settings(use_empty=True)
for name,r,h in [('Cartridge',.011,.067),('Shotshell',.018,.069),('Slug',.039,.112),('Case',.011,.046),('Cell',.013,.06)]:
    s=Sculpt()
    def turn(a,b,w,v,col):
        s.pipe([(0,0,-a*h),(0,0,-b*h)],[r*w,r*v],col,n=18)
    turn(0,.07,1.1,1.1,'dab46b')
    turn(.07,.12,.89,.89,'69402c')
    turn(.12,.32,1.,1.,'cb9048')
    turn(.32,.94 if name in ['Shotshell','Case','Cell'] else .76,1.,.95,{'Shotshell':'a43221','Cell':'277d76','Slug':'344759'}.get(name,'b27a3c'))
    turn(.94 if name in ['Shotshell','Case','Cell'] else .76,.96 if name in ['Shotshell','Case','Cell'] else .81,.97,.97,'e7c477')
    if name in ['Cartridge','Slug']:
        turn(.81,.92,.79,.63,'8c4225')
        turn(.92,1.,.63,.15,'da9054')
    else:turn(.96,.98,.86,.79,'352c29')
    turn(-.01,0,.34,.34,'5e4130')
    turn(-.019,-.01,.23,.23,'dbc69b')
    if name=='Shotshell':
        for i in range(12):
            a=i*tau/12
            s.pipe([(cos(a)*r,sin(a)*r,-.022),(cos(a)*r*.95,sin(a)*r*.95,-.064)],.0006,'e4693a',n=4)
    s.finish(name)
s=Sculpt();s.ball((0,0,0),(.015,)*3,'6e7c8a',n=20,m=10);s.finish('Ball')
bpy.ops.export_scene.gltf(filepath=str(OUT/'armory'/'loads.glb'),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_animations=False)
