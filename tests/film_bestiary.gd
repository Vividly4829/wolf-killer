extends "res://tests/film_winter_hunt.gd"
## Native studio shoot. Only camera and blocking belong to the preview.
## The skins, joints, materials and animation controllers belong to the game.
const SETS:={
	"arctic":[["armoured_polar_bear"],1.91,.965,0.],
	"grizzly":[["bear"],1.85,.935,0.],
	"timber":[["wolf"],.91,.85,0.],
	"stags":[["moose","deer"],4.12,1.61,2.42],
	"pack":[["wolf","wolf","wolf"],2.04,.69,1.135],
	"moon":[["werewolf"],1.86,.73,0.],
	"bears":[["bear","armoured_polar_bear"],3.18,1.08,2.15],
	"hares":[["rabbit","wererabbit"],3.79,1.47,1.69],
	"shore":[["duck","goose"],1.34,.48,.82],
	"guardians":[["guardian_cat","mink","cat_black"],1.02,.38,.517],
	"ravens":[["crow","crow","crow"],2.74,.59,1.53],
	"legion":[["legionary","legionary","legionary"],2.95,1.23,1.117],
	"rangers":[["raider","musketeer"],2.46,1.04,1.36],
	"regiments":[["confederate","nazi"],2.34,1.,1.23],
	"winter":[["sinterklaas","piet"],2.68,1.13,1.46],
	"rotting":[["zombie","troll"],4.05,1.68,1.84],
	"woods":[["gringe","creeper","pumpkin_man"],2.8,1.06,1.33],
	"frost":[["snowman","snowman","snowman"],3.27,1.22,1.46],
	"judgement":[["angel","devil"],3.29,1.36,2.17],
	"sleigh":[["santa"],4.72,1.63,0.],
	"myth":[["unicorn","headless_horseman"],4.12,1.7,3.13]
}
const STRAYS:=["rabbit","wererabbit","duck","goose","moose","guardian_cat","cat_black","bear","armoured_polar_bear"]
const VISUALS:={"werewolf":"night_beast","crow":"crow_model","headless_horseman":"headless_horseman_model","unicorn":"unicorn_model","snowman":"snowman_model","gringe":"gringe_model","creeper":"creeper_model","pumpkin_man":"pumpkin_man_model"}
const SOLDIERS:={"legionary":"legionary","musketeer":"musketeer","confederate":"period_soldier","nazi":"period_soldier","raider":"campaign_threat","angel":"supernatural_actor","devil":"supernatural_actor"}
var game: Node3D
var subjects: Array[Node3D]=[]
var stills:=false

func cast_member(id: String,index: int) -> Node3D:
	var m: Node3D
	if id in STRAYS:
		m=preload("res://scripts/animal_visual.gd").new()
		m.build(null,"guardian_cat" if id=="cat_black" else id,int(id=="cat_black"))
		if id in ["guardian_cat","cat_black"]:m.scale=Vector3.ONE*.18
	elif id=="wolf":
		m=preload("res://scripts/wolf.gd").new()
		game.add_child(m);m.configure(game,game.world.wolf_nav,1,451+index)
		m._hurt_label.hide()
	elif id in ["deer","mink"]:
		m=preload("res://scripts/wildlife.gd").new()
		m.game=game;m.species=id;m.appearance_seed=451
	elif id in SOLDIERS:
		m=load("res://scripts/"+SOLDIERS[id]+".gd").new()
		m.game=game;m.species=id;m.appearance_seed=453+index
	elif id in VISUALS:
		m=load("res://scripts/"+VISUALS[id]+".gd").new()
		if id in ["headless_horseman","gringe","pumpkin_man"]:m.rotation.y=PI
		if id=="snowman":m.appearance_seed=[4,0,2][index]
	else:
		m=preload("res://scripts/seasonal_enemy_model.gd").new()
		m.species=id;m.rotation.y=PI
		if id=="troll":m.scale=Vector3.ONE*1.45
	if not m.get_parent():game.add_child(m)
	m.process_mode=Node.PROCESS_MODE_DISABLED
	for mesh in m.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m

func direct(m: Node3D,id: String,index: int,t: float) -> void:
	var f:=t+index*.246
	var strike:=f>1.07 and f<1.71
	var dt:=1./30.
	if id in STRAYS:
		m.update_motion(0. if id=="moose" else 2.85,f,false,strike and id in ["bear","armoured_polar_bear","moose"])
		if id in ["rabbit","wererabbit"]:m.position.y+=maxf(0.,sin(m.motion_phase))*(.20 if id=="wererabbit" else .093)
	elif id=="wolf":
		m._time=f;m._animate(4.75,strike)
	elif id in ["deer","mink"]:
		m.animation.play(m.idle_clip if id=="deer" else "Run");m.animation.seek(fmod(f,m.animation.current_animation_length),true)
	elif id=="crow":
		m.position.y+=.15*sin(f*5)
		m.set_flight_pose("dive" if strike else "orbit",f)
	elif id=="unicorn":m.capture_pose(t,7.8,"charge" if strike else "gallop")
	elif id=="snowman":
		m.set_motion(1.9 if f<.67 else 0.,f>=.67 and f<1.47,f>=1.47 and f<1.78)
		m._process(dt)
	elif id in SOLDIERS:
		var body=m.model.get_child(0)
		if id=="angel":
			m.position.y+=.37+.099*sin(f*5)
			m.apply_network_flight("windup" if strike else "approach",f);m._process(dt)
		else:
			body.set_motion(2.48,false,id!="legionary",id=="legionary" and strike)
			if id=="devil":m.alerted=true;m._process(dt)
			if id in ["musketeer","confederate","nazi"]:body.reloading=strike
		body._process(dt)
	else:
		if id=="santa":m.position.y+=.45+.09*sin(f*2.8)
		if id=="creeper":m.set_fuse("fusing" if t>1.28 else "idle",clampf(t-1.28,0.,1.))
		m.set_motion(7.6 if id in ["werewolf","headless_horseman"] else 2.46,false,false,strike)
		m._process(dt)

func run() -> void:
	if DisplayServer.get_name()=="headless":quit(2);return
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(820,462)
	var args:=OS.get_cmdline_user_args()
	stills="--proof" in args
	for arg in args:
		if arg.begins_with("--shot="):selected=arg.trim_prefix("--shot=")
	seed(2589);rng.seed=18392
	view=SubViewport.new();view.size=Vector2i(960,540);view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;view.msaa_3d=Viewport.MSAA_4X
	view.mesh_lod_threshold=.51;root.add_child(view)
	stage=Node3D.new();view.add_child(stage)
	camera=Camera3D.new();stage.add_child(camera);camera.current=true;camera.near=.025
	set_scenery()
	for item in stage.get_children():
		if item is MultiMeshInstance3D:item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flakes.hide()
	env.fog_density=.032;env.ambient_light_energy=.33
	lights.rotation_degrees=Vector3(-36,48,0);lights.light_energy=.82
	lights.directional_shadow_max_distance=16
	lights.shadow_normal_bias=.28
	game=preload("res://tests/test_pumpkin_man.gd").Game.new()
	stage.add_child(game)
	for shot: String in SETS:
		if selected!="" and shot not in selected.split(","):continue
		var batch_info: Array=SETS[shot]
		var types: Array=batch_info[0]
		var height: float=batch_info[1];var center: float=batch_info[2]
		var speed: float={"arctic":2.85,"grizzly":2.85,"timber":4.75,"pack":4.5,"moon":5.1,"bears":2.7,"stags":0.,"hares":1.4,"shore":.57,"guardians":.86,"ravens":5.8,"sleigh":5.2,"myth":6.4,"frost":0.}.get(shot,1.63)
		for index in types.size():subjects.append(cast_member(types[index],index))
		var folder:="res://qa/realism/bestiary/"+shot
		DirAccess.make_dir_recursive_absolute(folder)
		for tick in 60:
			var t:=float(tick)/30.
			var z: float=(t-1.)*speed
			for index in types.size():
				var side:=index-(types.size()-1)*.5
				var m:=subjects[index]
				m.position=Vector3(side*float(batch_info[3]),.0,z-side*height*.128)
				direct(m,types[index],index,t)
			if stills and tick not in [13,43]:continue
			var angle: float=.569-t*.206 if shot in ["stags","bears","pack","moon","myth","shore","hares","guardians"] else .22-t*.17
			if shot in ["arctic","grizzly","timber"]:angle=1.2-.41*t
			if shot=="sleigh": angle=1.14-.24*t
			var focus:=Vector3(0,center,z+(1.98 if shot=="sleigh" else .88 if shot in ["arctic","grizzly"] else .69 if shot=="timber" else .0))
			frame(focus+Vector3(sin(angle),.006+sin(t*1.55)*.036,cos(angle))*height*1.843,focus,30.4)
			await process_frame;await RenderingServer.frame_post_draw
			if view.get_texture().get_image().save_jpg(folder.path_join("%03d.jpg"%tick),.965)!=OK:quit(1);return
		for m in subjects:m.free()
		subjects.clear()
		print("CAPTURED ",shot)
	view.queue_free()
	await process_frame
	quit()
