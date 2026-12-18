extends SceneTree
## Sample the shipped skeletons in motion, including zero speed.
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var fails:=0
	for animal in [preload("res://scripts/horse_model.gd").new(),preload("res://scripts/unicorn_model.gd").new()]:
		root.add_child(animal)
		animal.set_process(false)
		for speed in [0.,1.65,5.2,8.4,12.5]:
			var lowest:=INF
			var highest:=-INF
			var contact_error:=0.0
			var samples:=0
			var previous: Dictionary={}
			var duration: float=TAU/animal.stride_rate(speed)
			for frame in 121:
				var t:=duration*frame/120.
				animal.capture_pose(t,speed,"charge" if speed>10 else "gallop")
				animal.skeleton.force_update_all_bone_transforms()
				for code in animal.LEGS:
					var foot: Vector3=animal.skeleton.get_bone_global_pose(animal.bones["Paw_"+code]).origin
					foot.z+=speed*t
					lowest=minf(lowest,foot.y); highest=maxf(highest,foot.y)
					if previous.has(code) and absf(foot.y)<.008 and absf(previous[code].y)<.008:
						samples+=1
						contact_error+=absf(foot.z-previous[code].z)
					previous[code]=foot
			print(animal.asset_path," speed=",speed," min=",lowest," max=",highest," contact samples=",samples," slip_mm=",1000*contact_error/maxi(1,samples))
			if lowest<-.018 or lowest>.018 or (speed>0 and highest<.06) or samples<10 or contact_error/maxi(1,samples)>.006:fails+=1
		animal.free()
	print("EQUINE_STRIDES failures=",fails)
	quit(1 if fails else 0)
