extends SceneTree
## Native catalog footage. Fire once, recover, then time-compress the reload.
const Catalog=preload("res://scripts/weapon_catalog.gd")
const Motion=preload("res://scripts/firearm_motion.gd")
const Visual=preload("res://scripts/weapon_visual.gd")
const FILES:="res://qa/armory-art/north"
func _initialize() -> void:call_deferred("run")
func caption(layer:CanvasLayer,pos:Vector2,size:int,color:Color) -> Label:
	var label:=Label.new()
	layer.add_child(label)
	label.position=pos
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	return label

func run() -> void:
	OS.low_processor_usage_mode=false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var args:=OS.get_cmdline_user_args()
	var proof:="--proof" in args
	var picks:PackedStringArray=[]
	for arg in args:
		if arg.begins_with("--guns="):picks=arg.trim_prefix("--guns=").split(",")
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(960,540); root.content_scale_size=Vector2i(960,540)
	var studio:=Node3D.new(); root.add_child(studio)
	var env:=WorldEnvironment.new(); studio.add_child(env); env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("192c36")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("a7beca");env.environment.ambient_light_energy=.52
	var sky:=Sky.new();var sky_mat:=ProceduralSkyMaterial.new();sky.sky_material=sky_mat;env.environment.sky=sky
	sky_mat.sky_top_color=Color("9ab3c9");sky_mat.sky_horizon_color=Color("e5e1d5");sky_mat.ground_bottom_color=Color("303635");sky_mat.ground_horizon_color=Color("949996")
	env.environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	for settings in [[Vector3(-35,-30,0),1.25,Color("ffe7c9")],[Vector3(10,140,0),.5,Color("b9d7ee")]]:
		var light:=DirectionalLight3D.new();studio.add_child(light);light.rotation_degrees=settings[0];light.light_energy=settings[1];light.light_color=settings[2]
	var camera:=Camera3D.new();studio.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.position=Vector3(0,0,4)
	var layer:=CanvasLayer.new();root.add_child(layer)
	var title:=caption(layer,Vector2(32,26),24,Color("f1e5cd"))
	title.custom_minimum_size.x=896
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var stage:=caption(layer,Vector2(32,481),18,Color("e3ad6c"))
	var credit:=caption(layer,Vector2(762,487),12,Color("95b7bd"))
	credit.text="W O L F   I S L A N D   /   05"
	var line:=ColorRect.new();layer.add_child(line);line.position=Vector2(32,467);line.color=Color("bd905c")
	var shooter:=preload("res://scripts/player.gd").new()
	for i in Catalog.WEAPONS.size():
		if not Catalog.is_gun(i) or (not picks.is_empty() and str(i) not in picks):continue
		var spec:=Catalog.weapon(i)
		var dir:=FILES.path_join("%02d"%i)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		if not FileAccess.file_exists(dir.get_base_dir().path_join(".gdignore")):
			FileAccess.open(dir.get_base_dir().path_join(".gdignore"),FileAccess.WRITE).close()
		var pivot:=Node3D.new();studio.add_child(pivot)
		var gun:=Visual.new();pivot.add_child(gun);gun.build(i);gun.set_process(false)
		gun._hands.hide()
		shooter.weapon=gun;shooter.weapon_index=i;shooter._recoil=0.;shooter._recoil_speed=0.
		title.text="%02d   /   %s"%[i+1,spec.name]
		var pair:=i in [30,31,32]
		var rest:=Vector3(.13,.78 if pair else 1.12,-.019)
		pivot.rotation=rest
		var bounds:=gun.get_model_bounds()
		var box:AABB=pivot.transform*bounds
		camera.size=maxf(.51,maxf(box.size.y*1.63,box.size.x*.855))
		if i in [0,5,36]:camera.size*=1.11
		var origin:Vector3=-box.get_center()
		var framing:=camera.size
		pivot.position=origin
		await process_frame
		for k in 90:
			var reload_t:=clampf((k-30.)/53.,0.,1.)
			var active:=k>=30 and k<84
			var show_action:=Motion.pulse(reload_t,0.,.19,.84,1.)
			pivot.rotation=rest+Vector3(.026,-.122,.045)*show_action
			camera.size=framing*(1.+(.65 if i in [1,10,12,27,34] else .32 if i in [0,4,5,36] else .085)*show_action)
			pivot.position=-(pivot.basis*bounds.get_center())
			if i in [1,10,12,27,34]:pivot.position.y+=framing*.238*show_action
			if i in [0,4,5,36]:pivot.position.x+=framing*.27*show_action
			gun.animate_reload(reload_t,active)
			if k==9 or (pair and k==18):
				if k==18:gun.set_dual_ammo(spec.magazine-1)
				shooter.play_shot()
				gun.set_loaded(false)
			elif k>=84:gun.set_loaded(true)
			else:gun._process(1./30.)
			shooter._step_spring(1./30.)
			gun.position=Motion.travel(i,shooter._recoil)
			gun.rotation=Motion.tilt(i,shooter._recoil,gun._fired_hand)
			if k>=30 and k<84 and i in [0,4,5,36]:gun.rotation.x=.14*show_action
			line.size=Vector2(896.*k/89.,2.)
			stage.text=spec.reload_stages[mini(3,int(reload_t*4.))] if active else ("READY" if k<9 or k>=84 else "FIRE" if k<13 else "RECOVER")
			if proof and k not in [4,9,15,44,56,66,79]:continue
			await process_frame;await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			if image.save_jpg(dir.path_join("%03d.jpg"%k),.955)!=OK:quit(1);return
		shooter.weapon=null;pivot.free()
		print("FILMED ",i)
	shooter.free();studio.free();quit()
