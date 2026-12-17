extends SceneTree
## Read-only procedural art interchange. No profiles, gameplay, or audio.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://qa/armory-art/source")
	preload("res://scripts/weapon_model_builder.gd").use_authored_art=false
	var catalog=preload("res://scripts/weapon_catalog.gd")
	var manifest: Array=[]
	for index in catalog.WEAPONS.size():
		var builder=preload("res://scripts/weapon_model_builder.gd").new()
		var model: Dictionary=builder.build(index)
		var root_node: Node3D=model.root
		var meshes: Array= root_node.find_children("*","MeshInstance3D",true,false)
		var material_names: Dictionary={}
		for key in builder.materials: material_names[builder.materials[key]]=str(key)
		var parts: Array=[]
		for n in meshes.size():
			var mesh: MeshInstance3D=meshes[n]
			parts.append(str(root_node.get_path_to(mesh)))
			mesh.name="art_part_%04d"%n
			for surface in mesh.mesh.get_surface_count():
				var material: Material=mesh.mesh.surface_get_material(surface)
				var role: String=str(material_names.get(material,""))
				if material is ShaderMaterial:
					var finish:=StandardMaterial3D.new(); finish.albedo_color=material.get_shader_parameter("wood_color"); finish.roughness=.52
					material=finish; role="wood"
				elif role.is_empty():
					role="metal" if material is BaseMaterial3D and material.metallic>.5 else "other"
				if material!=null:
					material.resource_name="armory_"+role
					mesh.mesh.surface_set_material(surface,material)
		var state:=GLTFState.new(); var doc:=GLTFDocument.new()
		var error:=doc.append_from_scene(root_node,state)
		if error==OK: error=doc.write_to_filesystem(state,"res://qa/armory-art/source/%02d.glb"%index)
		if error!=OK: push_error("ARMORY_SOURCE_EXPORT_FAILED %d code %d"%[index,error]); quit(1); return
		manifest.append({"index":index,"id":catalog.WEAPONS[index].id,"parts":parts,"triangles":model.triangles,"actions":model.actions.keys()})
		root_node.free()
	var file:=FileAccess.open("res://qa/armory-art/source/manifest.json",FileAccess.WRITE); file.store_string(JSON.stringify(manifest,"\t"))
	print("ARMORY_SOURCE_EXPORTED ",manifest.size()); quit()
