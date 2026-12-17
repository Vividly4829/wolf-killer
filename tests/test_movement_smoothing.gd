extends SceneTree
var failures:=0
class Hunter extends "res://scripts/player.gd":
	func _ready() -> void: set_physics_process(false)
	func _tower_access(): return null
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func grid(blocked_cells: Array,gradient: float=0.0):
	var h:=[]; var b:=[]
	for z in 9:
		for x in 15:
			h.append(x*.25*gradient); b.append(1 if Vector2i(x,z) in blocked_cells else 0)
	var nav=preload("res://scripts/coastal_nav.gd").new()
	nav.setup({"width":15,"depth":9,"cellSize":.25,"origin":[0,0],"heights":h,"blocked":b})
	return nav
func run() -> void:
	var hunter:=Hunter.new(); root.add_child(hunter)
	hunter.nav=grid([Vector2i(6,4)])
	var p:=Vector3(.8,0,1); var safe:=true
	for tick in 100:
		var next: Vector3=hunter.move_ground(p,.025,0)
		safe=safe and hunter.nav.line_clear(p.x,p.z,next.x,next.z)
		p=next
	check(p.x>2.7 and safe,"continuous tangent clears a narrow trunk without crossing blocked cells")
	var wall:=[]
	for z in 9: wall.append(Vector2i(6,z))
	hunter.nav=grid(wall); p=Vector3(.8,0,1)
	for tick in 100: p=hunter.nav.move_position(p,.025,0)
	check(p.x<1.38 and absf(p.z-1)<.3,"long walls stay blocking without sideways auto-walk")
	hunter.nav=grid([],.69); var start:=Vector3(1,.69,1)
	var low: Vector3=hunter.move_ground(start,.04,0)
	hunter.nav=grid([],.71); start.y=.71
	var high: Vector3=hunter.move_ground(start,.04,0)
	check((high.x-start.x)/.04>.75 and absf(high.x-low.x)<.002,"crossing the old slope threshold no longer loses 72 percent speed")
	hunter.nav=grid([],1.1); start.y=1.1
	var uphill: Vector3=hunter.move_ground(start,.04,0)
	var downhill: Vector3=hunter.move_ground(start,-.04,0)
	check((uphill.x-start.x)/.04>.6 and absf(downhill.x-start.x)>.039,"steep valid slopes have smooth uphill effort and responsive descent")
	# A sharp unwalkable step retains its original graph barrier.
	var cliff=grid([])
	for z in 9:
		for x in range(7,15): cliff.heights[z*15+x]=3.0
	cliff.setup({"width":15,"depth":9,"cellSize":.25,"origin":[0,0],"heights":Array(cliff.heights),"blocked":Array(cliff.blocked)}); p=Vector3(1.2,0,1)
	for tick in 100: p=cliff.move_position(p,.025,0)
	check(p.x<1.63 and p.y<.01,"corner assistance cannot climb an invalid height step")
	hunter.queue_free(); await process_frame
	print("MOVEMENT_SMOOTHING failures=",failures); quit(1 if failures else 0)
