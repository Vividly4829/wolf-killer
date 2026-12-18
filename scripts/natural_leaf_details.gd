extends RefCounted
## The original scenery exporter sampled individual faces from dense leaves.
## Rebuild sampled leaf fragments and replace small bare red twig clumps with
## photographed shrubs. Trunks, source files and collision meshes remain.
static var cache: Dictionary = {}
static var material: ShaderMaterial
static var shrub_mesh: Mesh

static func attach(instance: MeshInstance3D,key: String) -> void:
	if not cache.has(key): cache[key]=rebuild(instance.mesh)
	var result: Dictionary=cache[key]
	if result.count==0: return
	instance.mesh=result.body
	if not result.shrubs.is_empty():
		if shrub_mesh==null:
			var library: Node3D=(load("res://assets/foliage/shrub-library.glb") as PackedScene).instantiate()
			shrub_mesh=library.get_node("Vaccinium").mesh; library.free()
		var bushes:=MultiMeshInstance3D.new();bushes.name="RepairedIslandShrubs"
		bushes.set_meta("natural_leaf_details",true)
		bushes.multimesh=MultiMesh.new();bushes.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		bushes.multimesh.mesh=shrub_mesh;bushes.multimesh.instance_count=result.shrubs.size()
		for index in result.shrubs.size():
			var shrub: Dictionary=result.shrubs[index]
			var scale:=Vector3(clampf(shrub.height*.65,.65,1.2),clampf(shrub.height*.55,.7,1.25),clampf(shrub.height*.65,.65,1.2))
			scale*=Vector3(.89,.53,.89)
			var pose:=Transform3D(Basis(Vector3.UP,index*2.39996).scaled(scale),shrub.base+Vector3.UP*.18*scale.y)
			bushes.multimesh.set_instance_transform(index,pose)
		var brush:=preload("res://scripts/natural_forest.gd").make_material()
		brush.set_shader_parameter("low_brush",true)
		bushes.material_override=brush
		bushes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.add_child(bushes)
	if result.leaves==null: return
	var leaves:=MeshInstance3D.new()
	leaves.name="NaturalFoliage"
	leaves.set_meta("natural_leaf_details",true)
	leaves.mesh=result.leaves
	# A separate material gives thin leaves light transmission and seasonal
	# colour instead of treating their back faces like opaque building panels.
	if material==null:
		material=ShaderMaterial.new()
		material.shader=preload("res://assets/foliage/leaves.gdshader")
		material.set_shader_parameter("wind_amount",.006)
	leaves.material_override=material.duplicate()
	leaves.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.add_child(leaves)

static func root_of(parents: PackedInt32Array,index: int) -> int:
	while parents[index]!=index: index=parents[index]
	return index

static func twig_grid(source: ArrayMesh) -> Dictionary:
	# Red dogwood stems survive the source export, but their leaves were sampled
	# independently in a loose cloud. Use the actual woody edges as attachment
	# points so restored shrub leaves cannot hover metres beyond their branches.
	var grid: Dictionary={}
	for surface in source.get_surface_count():
		var arrays:=source.surface_get_arrays(surface)
		var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(points.size())
			for i in points.size(): indices[i]=i
		for triangle in indices.size()/3:
			var i:=indices[triangle*3]
			if i>=colors.size(): continue
			var c:=colors[i]
			if c.r<.10 or c.g>c.r*.32 or c.b>c.r*.40: continue
			for edge in 3:
				var a:=points[indices[triangle*3+edge]]
				var b:=points[indices[triangle*3+(edge+1)%3]]
				var steps:=clampi(ceili(a.distance_to(b)/.12),1,32)
				for step in steps+1:
					var p:=a.lerp(b,float(step)/steps)
					var cell:=Vector3i((p/2).floor())
					if not grid.has(cell): grid[cell]=[]
					grid[cell].append(p)
	return grid

static func on_twig(center: Vector3,grid: Dictionary) -> Vector3:
	var cell:=Vector3i((center/2).floor())
	var nearest:=Vector3.INF; var distance:=.45*.45
	for x in range(-1,2):
		for y in range(-1,2):
			for z in range(-1,2):
				for point: Vector3 in grid.get(cell+Vector3i(x,y,z),[]):
					var d:=center.distance_squared_to(point)
					if d<distance: distance=d; nearest=point
	if nearest.is_finite(): return nearest+(center-nearest).normalized()*.025
	return Vector3.INF

static func rebuild(source: ArrayMesh) -> Dictionary:
	var body:=ArrayMesh.new()
	var foliage:=SurfaceTool.new(); foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=0
	var generated:=0
	var twigs:=twig_grid(source)
	var occupied: Dictionary={}
	var shrubs: Array[Dictionary]=[]
	for surface in source.get_surface_count():
		var arrays:=source.surface_get_arrays(surface)
		var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(points.size())
			for i in points.size(): indices[i]=i
		var parents:=PackedInt32Array(); parents.resize(indices.size()/3)
		var joined: Dictionary={}
		for triangle in parents.size():
			parents[triangle]=triangle
			for corner in 3:
				var point:=points[indices[triangle*3+corner]]
				if joined.has(point):
					var a:=root_of(parents,triangle); var b:=root_of(parents,joined[point])
					if a!=b: parents[a]=b
				else: joined[point]=triangle
		var groups: Dictionary={}
		for triangle in parents.size():
			var id:=root_of(parents,triangle)
			if not groups.has(id): groups[id]=[]
			groups[id].append(triangle)
		var kept:=PackedInt32Array()
		for group: Array in groups.values():
			var sample: int=indices[int(group[0])*3]
			var color: Color=colors[sample] if sample<colors.size() else Color.WHITE
			var leaf_color:=color.g>color.r*.78 and color.g>color.b*1.16 and color.b<.5
			# The second dogwood batch uses a separate ochre bark swatch.
			var dogwood:=absf(color.r-48./255.)<.003 and absf(color.g-27./255.)<.003 and absf(color.b-14./255.)<.003
			var red_stem:=dogwood or (color.r>.10 and color.g<color.r*.32 and color.b<color.r*.40)
			var vertices: Dictionary={}
			if (group.size()<=4 and leaf_color) or red_stem:
				for triangle: int in group:
					for corner in 3: vertices[points[indices[triangle*3+corner]]]=true
			var leaf:=not vertices.is_empty()
			var center:=Vector3.ZERO
			var lo:=Vector3.INF; var hi:=-Vector3.INF
			for p: Vector3 in vertices:
				center+=p; lo=lo.min(p); hi=hi.max(p)
			if red_stem and hi.y-lo.y>.45 and hi.y-lo.y<3.2 and hi.x-lo.x<1.8 and hi.z-lo.z<1.8:
				var base:=Vector3.ZERO;var roots:=0
				for p: Vector3 in vertices:
					if p.y<lo.y+.045:base+=p;roots+=1
				base/=maxi(roots,1);base.y=lo.y
				var merged:=false
				for shrub: Dictionary in shrubs:
					if Vector3(shrub.base).distance_squared_to(base)<.20:
						shrub.height=maxf(shrub.height,hi.y-lo.y);merged=true;break
				if not merged:shrubs.append({"base":base,"height":hi.y-lo.y})
				count+=1;continue
			leaf=leaf and leaf_color
			if leaf:
				center/=vertices.size()
				var extent:=hi-lo
				leaf=extent.length()>.035 and extent.length()<1.35
			if not leaf:
				for triangle: int in group:
					for corner in 3: kept.append(indices[triangle*3+corner])
				continue
			var triangle: int=group[0]
			var a:=points[indices[triangle*3]]; var b:=points[indices[triangle*3+1]]; var c:=points[indices[triangle*3+2]]
			var normal: Vector3=(b-a).cross(c-a).normalized()
			if normal.length_squared()<.5: normal=Vector3.UP
			var axis: Vector3=(b-a).normalized()
			if axis.length_squared()<.5: axis=Vector3.RIGHT
			var side:=normal.cross(axis).normalized()
			# Detached sampled canopy/grass faces are not valid branches. The
			# existing instanced tree canopies and round ground cover already supply
			# their silhouettes; retain only leaves attached to real shrub twigs.
			center=on_twig(center,twigs)
			if not center.is_finite():
				count+=1; continue
			var cell:=Vector3i((center/.10).floor())
			if int(occupied.get(cell,0))>=2:
				count+=1; continue
			occupied[cell]=int(occupied.get(cell,0))+1
			var size:=clampf((hi-lo).length()*.28,.035,.085)
			var rim: Array[Vector2]=[Vector2(-.7,0),Vector2(-.25,-.40),Vector2(.35,-.28),Vector2(.75,0),Vector2(.35,.28),Vector2(-.25,.4)]
			var ridge:=center+normal*size*.10
			var tint:=Color(.40,.265,.075).lerp(Color(.53,.37,.12),fposmod(center.x*1.7+center.z*.93,1.0))
			for k in rim.size():
				var p:=center+(axis*rim[k].x+side*rim[k].y)*size
				var q:=center+(axis*rim[(k+1)%rim.size()].x+side*rim[(k+1)%rim.size()].y)*size
				var folded: Vector3=(p-ridge).cross(q-ridge).normalized()
				foliage.set_normal(folded); foliage.set_color(tint)
				for point: Vector3 in [ridge,p,q]: foliage.add_vertex(point)
			generated+=1
			count+=1
		if not kept.is_empty():
			arrays[Mesh.ARRAY_INDEX]=kept
			body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			body.surface_set_material(body.get_surface_count()-1,source.surface_get_material(surface))
	return {"body":body if count>0 else source,"leaves":foliage.commit() if generated>0 and shrubs.is_empty() else null,"count":count,"generated":generated,"shrubs":shrubs}
