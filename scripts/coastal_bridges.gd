extends Node3D
var routes:Array=[]
var active_route:Dictionary={}
var art=preload("res://scripts/harbour_art.gd").new()
## Fictional gameplay crossings, separate from the surveyed as-is island asset.
func build(data: Dictionary) -> void:
	routes=data.bridges
	for route: Dictionary in data.bridges:
		active_route=route
		var a := Vector3(route.a[0],route.a[1],route.a[2])
		var b := Vector3(route.b[0],route.b[1],route.b[2])
		var forward := (b-a).normalized()
		var right := forward.cross(Vector3.UP).normalized()
		var up := right.cross(forward).normalized()
		var basis := Basis(right,up,-forward)
		var length := a.distance_to(b)
		box(route.name+" deck",(a+b)*.5-up*.12,Vector3(float(route.get("width",4.2)),.24,length+1.2),basis)
		for side in [-1,1]:
			var sections:=ceili(length/.75)
			var run_start:=-1
			for section in range(sections+1):
				var rail:Vector3=a.lerp(b,(section+.5)/sections)+right*side*(float(route.get("width",4.2))*.5-.08)+Vector3.UP
				var clear:bool=section<sections and not junction(rail-Vector3.UP)
				if clear and run_start<0: run_start=section
				if not clear and run_start>=0:
					var center:Vector3=a.lerp(b,(run_start+section)*.5/sections)+right*side*(float(route.get("width",4.2))*.5-.08)+Vector3.UP
					box("Handrail",center,Vector3(.12,.13,(section-run_start)*length/sections+.04),basis)
					run_start=-1
			for step in range(ceili(length/2.5)+1):
				var p: Vector3 = a.lerp(b,minf(1.0,step*2.5/length))+right*side*(float(route.get("width",4.2))*.5-.08)
				if junction(p): continue
				box("Timber post",p+Vector3.UP*.35,Vector3(.17,1.6,.17),Basis.IDENTITY)
		for step in range(ceili(length/.32)):
			box("Deck board",a.lerp(b,minf(1.0,step*.32/length))+up*.008,Vector3(float(route.get("width",4.2))-.05,.025,.29),basis,false)
		# Visible trestles beneath the added spans, batched with their decking.
		if "footbridge" in route.name:
			for step in range(1,ceili(length/6)):
				var p := a.lerp(b,step*6.0/length)
				for side in [-1,1]:
					var depth := maxf(.5,p.y+.5)
					box("Bridge piling",p+right*side*1.3-Vector3.UP*depth*.5,Vector3(.3,depth,.3),Basis.IDENTITY,false)
	art.finish(self)

func box(label: String,p: Vector3,dimensions: Vector3,orientation: Basis,collision: bool = true) -> void:
	var profile: String={"Deck board":"BridgeBoard","Timber post":"BridgePost","Bridge piling":"Pile"}.get(label,"OakBeam")
	var tint:=Color("957a5e") if profile=="OakBeam" else Color.WHITE
	art.add(profile,Transform3D(orientation.scaled_local(dimensions),p),tint)
	if collision:
		var body := StaticBody3D.new()
		body.name = label
		body.transform = Transform3D(orientation,p)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collider.shape = shape
		body.add_child(collider)
		add_child(body)

func junction(p: Vector3) -> bool:
	for route:Dictionary in routes:
		if route==active_route: continue
		var a:=Vector3(route.a[0],route.a[1],route.a[2]); var b:=Vector3(route.b[0],route.b[1],route.b[2])
		var closest:=Geometry3D.get_closest_point_to_segment(p,a,b)
		if absf(closest.y-p.y)<1.2 and Vector2(closest.x-p.x,closest.z-p.z).length()<float(route.get("width",4.2))*.5+.35: return true
	return false
