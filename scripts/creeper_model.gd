extends Node3D
## Original procedural voxel model: mottled green blocks and four short legs.
var legs: Array[Node3D]=[]
var pieces: Array[MeshInstance3D]=[]
var face_pieces: Array[MeshInstance3D]=[]
var normal_material: StandardMaterial3D
var white_material: StandardMaterial3D
var face_material: StandardMaterial3D
var motion:=0.0
var phase:=0.0
var fuse_state:="idle"
var fuse_progress:=0.0
var flash_on:=false
func _ready() -> void:
	var pixels:=Image.create(16,16,false,Image.FORMAT_RGB8)
	var random:=RandomNumberGenerator.new(); random.seed=771932
	var colors: Array[Color]=[Color("529a37"),Color("80bd53"),Color("275b24"),Color("a0c66c"),Color("45802e"),Color("729c43")]
	for y in 16:
		for x in 16: pixels.set_pixel(x,y,colors[random.randi_range(0,colors.size()-1)])
	normal_material=StandardMaterial3D.new(); normal_material.albedo_texture=ImageTexture.create_from_image(pixels)
	normal_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST; normal_material.roughness=1
	white_material=StandardMaterial3D.new(); white_material.albedo_color=Color("ffffef")
	white_material.emission_enabled=true; white_material.emission=Color("fffdd9"); white_material.emission_energy_multiplier=.65
	face_material=StandardMaterial3D.new(); face_material.albedo_color=Color("101e0e"); face_material.roughness=1
	block(self,Vector3(0,.84,0),Vector3(.42,.86,.38),normal_material)
	block(self,Vector3(0,1.54,0),Vector3(.62,.62,.62),normal_material)
	for x in [-1,1]:
		for z in [-1,1]:
			var leg:=Node3D.new(); leg.name="Leg_%d_%d"%[x,z]; leg.position=Vector3(x*.16,.41,z*.18); add_child(leg); legs.append(leg)
			block(leg,Vector3(0,-.20,0),Vector3(.20,.42,.24),normal_material)
	# Pixel face remains dark during white flashes so the warning reads at range.
	for side in [-1,1]:
		face_pieces.append(block(self,Vector3(side*.145,1.615,.314),Vector3(.15,.15,.012),face_material,false))
		face_pieces.append(block(self,Vector3(side*.10,1.385,.314),Vector3(.095,.135,.012),face_material,false))
	face_pieces.append(block(self,Vector3(0,1.48,.314),Vector3(.115,.19,.012),face_material,false))
	face_pieces.append(block(self,Vector3(0,1.40,.314),Vector3(.29,.06,.012),face_material,false))
func block(parent: Node3D,p: Vector3,size: Vector3,material: Material,skin: bool=true) -> MeshInstance3D:
	var part:=MeshInstance3D.new(); var mesh:=BoxMesh.new(); mesh.size=size
	part.mesh=mesh; part.position=p; part.material_override=material; parent.add_child(part)
	if skin: pieces.append(part)
	return part
func set_motion(speed: float,_crouch: bool=false,_aim: bool=false,_attack: bool=false) -> void: motion=speed
func set_fuse(state: String,progress: float) -> void:
	fuse_state=state; fuse_progress=clampf(progress,0,1)
	var charging:=state=="fusing"
	flash_on=charging and int(fuse_progress*(7.0+fuse_progress*5.0))%2==0
	for piece in pieces: piece.material_override=white_material if flash_on else normal_material
	scale=Vector3(1+fuse_progress*.18,1+fuse_progress*.12,1+fuse_progress*.18) if charging else Vector3.ONE
	visible=state!="spent"
	if charging or state in ["dead","down","spent"]:
		for leg in legs: leg.rotation.x=0
func _process(delta: float) -> void:
	if fuse_state in ["fusing","dead","down","spent"]: return
	phase+=delta*maxf(0,motion)*5
	for i in legs.size(): legs[i].rotation.x=sin(phase+(PI if i in [0,3] else 0))*.55*clampf(motion/2,0,1)
