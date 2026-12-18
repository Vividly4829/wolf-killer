extends Node3D
## Root-legged woodland spirit. Six luminous eyes remain visible during its warning.
var legs: Array[Node3D]=[]
var pieces: Array[MeshInstance3D]=[]
var face_pieces: Array[MeshInstance3D]=[]
var white_material: StandardMaterial3D
var face_material: StandardMaterial3D
var motion:=0.0
var phase:=0.0
var fuse_state:="idle"
var fuse_progress:=0.0
var flash_on:=false
func _ready() -> void:
	var art=preload("res://scripts/festival_art.gd")
	white_material=StandardMaterial3D.new()
	white_material.emission_enabled=true; white_material.emission=Color("fffdd9"); white_material.emission_energy_multiplier=.65
	face_material=StandardMaterial3D.new()
	face_material.albedo_color=Color("29251e")
	face_material.emission_enabled=true; face_material.emission=Color("b79236")
	for key in ["Briar","Bramble"]:
		pieces.append(art.attach(self,key))
	for x in [-1,1]:
		for z in [-1,1]:
			var leg:=Node3D.new(); leg.name="Leg_%d_%d"%[x,z]; leg.position=Vector3(x*.16,.41,z*.18); add_child(leg); legs.append(leg)
			pieces.append(art.attach(leg,"RootFoot"))
		for n in 3:
			var eye: MeshInstance3D=art.attach(self,"FaeEye")
			eye.position=Vector3(x*(.084+.051*n),1.464+.031*n,.237-.015*n)
			eye.scale=Vector3.ONE*(1.0-.14*n)
			eye.material_override=face_material
			eye.set_meta("rest_y",eye.position.y)
			face_pieces.append(eye)
func set_motion(speed: float,_crouch: bool=false,_aim: bool=false,_attack: bool=false) -> void: motion=speed
func set_fuse(state: String,progress: float) -> void:
	fuse_state=state; fuse_progress=clampf(progress,0,1)
	var charging:=state=="fusing"
	flash_on=charging and int(fuse_progress*(7.0+fuse_progress*5.0))%2==0
	for piece in pieces:
		var paint: Material=white_material if flash_on else null
		if piece.material_override!=paint: piece.material_override=paint
	scale=Vector3(1+fuse_progress*.18,1+fuse_progress*.12,1+fuse_progress*.18) if charging else Vector3.ONE
	visible=state!="spent"
	if charging or state in ["dead","down","spent"]:
		for leg in legs: leg.rotation.x=0
func _process(delta: float) -> void:
	if fuse_state in ["fusing","dead","down","spent"]: return
	phase+=delta*maxf(0,motion)*5
	var stride:=clampf(motion/2,0,1)
	for i in legs.size():
		var cycle: float=phase+(PI if i in [0,3] else 0)
		legs[i].rotation.x=sin(cycle)*.55*stride
		legs[i].position.y=.41+maxf(0,cos(cycle))*.045*stride
	pieces[0].rotation.z=sin(phase)*.045*stride
	pieces[0].rotation.x=cos(phase*2.)*.043*stride
	pieces[1].rotation.y=sin(phase*.52)*.077*stride
	pieces[1].position.y=.034*absf(cos(phase))*stride
	for eye in face_pieces:eye.position.y=eye.get_meta("rest_y",eye.position.y)+pieces[1].position.y
