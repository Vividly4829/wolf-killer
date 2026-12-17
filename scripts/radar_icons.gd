extends RefCounted

static func icon(canvas: Control,animal: Node3D,p: Vector2,c: Color) -> void:
	var species: String = "werewolf" if animal.get("werewolf") == true else ("wolf" if animal is IslandWolf else str(animal.get("species")))
	species_icon(canvas,species,p,c)
static func species_icon(canvas: Control,species: String,p: Vector2,c: Color) -> void:
	canvas.draw_circle(p,8,Color(.025,.045,.06,.85))
	if species=="crow":
		ellipse(canvas,p+Vector2(0,1),Vector2(2.2,4),c)
		for side in [-1,1]:
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(side*1,0),p+Vector2(side*7,-5),p+Vector2(side*6,0),p+Vector2(side*3,3)]),c)
		canvas.draw_line(p+Vector2(0,-3),p+Vector2(2,-5),c,1.5)
	elif species in ["duck","goose"]:
		ellipse(canvas,p+Vector2(-1,2),Vector2(5,3),c)
		var head := p+Vector2(4,-5 if species == "goose" else -2)
		canvas.draw_line(p+Vector2(3,2),head,c,2); canvas.draw_circle(head,2,c); canvas.draw_line(head,head+Vector2(4,0),c,2)
	elif species in ["rabbit","wererabbit"]:
		canvas.draw_circle(p+Vector2(0,2),4,c)
		for side in [-1,1]: ellipse(canvas,p+Vector2(side*2,-4),Vector2(1.5,4),c)
	elif species in ["deer","moose"]:
		canvas.draw_circle(p+Vector2(0,2),3,c)
		for side in [-1,1]:
			canvas.draw_line(p,p+Vector2(side*5,-6),c,1.5)
			canvas.draw_line(p+Vector2(side*3,-3),p+Vector2(side*6,-3),c,1.5)
	elif species in ["wolf","werewolf","bear","armoured_polar_bear"]:
		canvas.draw_circle(p+Vector2(0,1),4,c)
		for side in [-1,1]:
			if species in ["bear","armoured_polar_bear"]: canvas.draw_circle(p+Vector2(side*4,-3),2.5,c)
			else: canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(side*2,-2),p+Vector2(side*5,-6),p+Vector2(side*5,1)]),c)
		canvas.draw_circle(p+Vector2(0,3),1.5,Color("19212a"))
		if species == "werewolf": canvas.draw_line(p+Vector2(-6,6),p+Vector2(6,6),c,2)
		if species=="armoured_polar_bear": canvas.draw_rect(Rect2(p+Vector2(-5,-1),Vector2(10,4)),Color("9caebd"),false,1.5)
	elif species=="headless_horseman":
		ellipse(canvas,p+Vector2(0,2),Vector2(5,2.5),c)
		canvas.draw_line(p+Vector2(3,2),p+Vector2(4,-3),c,2)
		canvas.draw_line(p+Vector2(4,-3),p+Vector2(7,-2),c,2)
		canvas.draw_line(p+Vector2(-1,0),p+Vector2(-1,-5),c,3)
		for side in [-1,1]: canvas.draw_line(p+Vector2(side*3,3),p+Vector2(side*4,6),c,1.5)
	elif species=="snowman":
		canvas.draw_circle(p+Vector2(0,3),4,c)
		canvas.draw_circle(p+Vector2(0,-3),3,c)
		canvas.draw_line(p+Vector2(-4,0),p+Vector2(4,0),Color("96eeff"),1.5)
		canvas.draw_line(p+Vector2(0,-3),p+Vector2(5,-3),Color("ffad38"),1.6)
		for y in [2,4]: canvas.draw_circle(p+Vector2(0,y),.9,Color("19212a"))
	elif species=="gringe":
		ellipse(canvas,p+Vector2(0,2),Vector2(4,4),c)
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-1),p+Vector2(0,-7),p+Vector2(5,-2)]),c)
		canvas.draw_polyline(PackedVector2Array([p+Vector2(-3,2),p+Vector2(0,4),p+Vector2(3,1)]),Color("19212a"),1.5)
	elif species in ["sinterklaas","piet","santa"]:
		canvas.draw_circle(p+Vector2(0,2),3.5,c)
		if species=="sinterklaas":
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-4,-1),p+Vector2(0,-8),p+Vector2(4,-1)]),c)
			canvas.draw_line(p+Vector2(0,-6),p+Vector2(0,-2),Color("19212a"),1)
			canvas.draw_line(p+Vector2(-2,-4),p+Vector2(2,-4),Color("19212a"),1)
		elif species=="santa":
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-1),p+Vector2(2,-7),p+Vector2(5,-1)]),c)
			canvas.draw_circle(p+Vector2(3,-6),1.5,Color.WHITE)
		else:
			ellipse(canvas,p+Vector2(0,-2),Vector2(5,2),c)
			canvas.draw_line(p+Vector2(1,-3),p+Vector2(4,-7),c,2)
	elif species=="creeper":
		canvas.draw_rect(Rect2(p+Vector2(-5,-5),Vector2(10,10)),c)
		var ink:=Color("19212a")
		for side in [-1,1]: canvas.draw_rect(Rect2(p+Vector2(side*3-1,-3),Vector2(2,2)),ink)
		canvas.draw_rect(Rect2(p+Vector2(-1,-1),Vector2(2,4)),ink)
		canvas.draw_rect(Rect2(p+Vector2(-3,1),Vector2(6,2)),ink)
	elif species=="pumpkin_man":
		ellipse(canvas,p+Vector2(0,1),Vector2(6,5),c)
		canvas.draw_line(p+Vector2(0,-4),p+Vector2(1,-7),c,2)
		for side in [-1,1]:
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(side*1,-1),p+Vector2(side*4,-1),p+Vector2(side*2,-3)]),Color("19212a"))
		canvas.draw_polyline(PackedVector2Array([p+Vector2(-4,2),p+Vector2(-2,4),p+Vector2(0,2),p+Vector2(2,4),p+Vector2(4,2)]),Color("19212a"),1.5)
	elif species=="zombie":
		skull(canvas,p,c)
		canvas.draw_line(p+Vector2(-6,4),p+Vector2(6,-4),Color("bbdc81"),1.5)
	elif species=="troll":
		ellipse(canvas,p+Vector2(0,1),Vector2(5,5),c)
		for side in [-1,1]:
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(side*3,-2),p+Vector2(side*7,-5),p+Vector2(side*5,2)]),c)
			canvas.draw_circle(p+Vector2(side*2,-1),1,Color("19212a"))
		canvas.draw_line(p+Vector2(-2,4),p+Vector2(2,4),Color("19212a"),2)
	elif species == "mink":
		ellipse(canvas,p,Vector2(5,2),c); canvas.draw_line(p+Vector2(-4,0),p+Vector2(-7,-4),c,2); canvas.draw_circle(p+Vector2(5,-1),2,c)
	else:
		canvas.draw_circle(p+Vector2(0,-4),2.5,c); canvas.draw_line(p,p+Vector2(0,5),c,3); canvas.draw_line(p+Vector2(-4,1),p+Vector2(4,1),c,2)
static func ellipse(canvas: Control,p: Vector2,r: Vector2,c: Color) -> void:
	var points := PackedVector2Array()
	for i in 12: points.append(p+Vector2(cos(i*TAU/12),sin(i*TAU/12))*r)
	canvas.draw_colored_polygon(points,c)

static func skull(canvas: Control,p: Vector2,c: Color) -> void:
	canvas.draw_circle(p,4.5,Color("162129"))
	canvas.draw_circle(p+Vector2(0,-1),3.5,c)
	canvas.draw_rect(Rect2(p+Vector2(-2,1),Vector2(4,3)),c)
	for side in [-1,1]: canvas.draw_circle(p+Vector2(side*1.5,-1),1,Color("162129"))
	canvas.draw_line(p+Vector2(0,2),p+Vector2(0,4),Color("162129"),1)
