extends SceneTree
const Store=preload("res://scripts/progress_store.gd")

func _initialize() -> void:
	var host=Store.new()
	var split=preload("res://scripts/split_session.gd").new()
	var folder: String=host.save_path.get_base_dir()
	if not folder.begins_with("user://test-runs/") or split.secondary_save_path.get_base_dir()!=folder:
		push_error("Unsafe save location")
		quit(1)
		return
	var ok:=true
	var paths: Array[String]=[]
	for requested in ["user://progress.cfg",split.secondary_save_path,"user://progress_local_controller_p3.cfg","user://progress_local_controller_p4.cfg","user://../progress.cfg","user://qa_progress.cfg"]:
		var profile=Store.new()
		profile.save_path=requested
		var path: String=profile.save_path
		if path.get_base_dir()!=folder or path.contains(".."):
			push_error("Path escaped sandbox")
			quit(1)
			return
		if paths.has(path): continue
		paths.append(path)
		profile.money=paths.size()*100
		ok=profile.seal_progress() and ok
		var other=Store.new()
		other.save_path=path
		other.load_progress()
		ok=ok and other.money==profile.money and FileAccess.file_exists(path+".bak")
	ok=ok and paths.size()==5 and paths[0]==host.save_path
	for path in paths:
		for suffix in ["",".bak"]:
			ok=DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))==OK and ok
	split.free()
	print("SAVE_ISOLATION ",ok," ",folder)
	quit(0 if ok else 1)
