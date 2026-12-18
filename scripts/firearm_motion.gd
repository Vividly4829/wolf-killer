extends RefCounted
## Presentation only. Timers, ammo, hit direction and shot cadence belong to the game.
const HANDGUNS:=[4,6,7,8,9,10,11,12,27,28,30,31,32,33,37]
const HEAVY:=[0,1,5,13,14,15,17,34,36]
const LOADS:=preload("res://assets/models/armory/loads.glb")
static var props: Dictionary={}

static func firearm(index:int) -> bool:
	return preload("res://scripts/weapon_catalog.gd").is_gun(index)

static func frequency(index:int) -> float:
	if index in [26,33,35,37]:return 40.
	if index in [34,36]:return 21.
	if index in HEAVY:return 24.
	if index in HANDGUNS:return 30.
	return 32.

static func travel(index:int,kick:float) -> Vector3:
	var pistol:=index in HANDGUNS
	return Vector3((.005 if pistol else -.003)*kick,-.007*kick*kick,kick*(.047 if pistol else .073))

static func tilt(index:int,kick:float,hand:int=0) -> Vector3:
	var pistol:=index in HANDGUNS
	var side:float=-1. if hand==1 else 1.
	return Vector3(kick*(.19 if pistol else .105),side*kick*.013,side*kick*(.043 if pistol else .017))

static func pulse(t:float,start:float,peak:float,release:float,end:float) -> float:
	return smoothstep(start,peak,t)*(1.-smoothstep(release,end,t))

static func load_mesh(key:String) -> Mesh:
	if props.is_empty():
		var lib:=LOADS.instantiate()
		for n in lib.find_children("*","MeshInstance3D",true,false):
			props[n.name]=n.mesh
		lib.free()
	return props[key]

static func stage_prop(v:Node3D,key:String,where:Vector3,angle:Vector3) -> void:
	if not v._round:
		v._round=MeshInstance3D.new()
		v._round.name="LoadingProp"
		v._round.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v._parts.add_child(v._round)
	v._round.mesh=load_mesh(key)
	v._round.position=where
	v._round.rotation=angle
	v._round.visible=true

static func feed(v:Node3D,p:float,port:Vector3,kind:String,count:int=1,begin:float=.39,end:float=.83) -> void:
	var f:=clampf((p-begin)/(end-begin),0.,1.)*count
	var u:=f-floorf(f)
	var approach:=smoothstep(.08,.69,u)
	var lift:=sin(PI*approach)
	var hand:=Vector3(.055,.035,.053)
	var from:=port+Vector3(.075,-.155,.138)
	var point:=from.lerp(port,approach)+Vector3(.025,.123,.031)*lift
	var weight:=pulse(p,begin-.1,begin,end,end+.08)
	var target:=point+hand
	target=target.lerp(from+hand,smoothstep(.71,1.,u))
	v._offhand.position=v._offhand_rest.lerp(target,weight)
	v._offhand.rotation.z=PI*.5-weight*(.9+.36*lift)
	v._offhand.rotation.x=weight*(-.4+.55*approach)
	if p>begin and p<end and u>.025 and u<.735:
		stage_prop(v,kind,point,Vector3(-.42*lift,-.32*lift,0))

static func reload_pose(v:Node3D,p:float) -> void:
	var i:int=v._index
	var a:Dictionary=v._actions
	var open:=pulse(p,.035,.204,.804,.965)
	var close:=pulse(p,.82,.94,.947,1.)
	var bolt:=pulse(p,.18,.375,.716,.875)
	var capacity:int=preload("res://scripts/weapon_catalog.gd").WEAPONS[i].magazine
	var rounds:int=clampi(v.reload_rounds,1,capacity) if v.reload_rounds>0 else capacity
	match v._action:
		"bolt":
			v._set_rotation("bolt",2,-1.13*open)
			a.bolt.position.z+=bolt*.139
			feed(v,p,Vector3(.006,.103,-.076),"Cartridge",1,.399,.689)
			v._offhand.position=v._offhand.position.lerp(a.bolt.position+Vector3(.092,.027,.02),pulse(p,.0,.1,.30,.41)+pulse(p,.66,.728,.927,1.))
		"toggle":
			var drop:=pulse(p,.025,.223,.39,.55)
			var rack:=pulse(p,.59,.729,.755,.846)
			v._set_rotation("toggle",0,-rack*1.22)
			a.drum.position+=Vector3(-.066,-.225,.044)*drop
			a.drum.rotation.z=-.31*drop
			v._offhand.position=v._offhand_rest.lerp(a.drum.position+Vector3(-.064,.045,.03),pulse(p,.0,.075,.5,.59))
			v._offhand.position=v._offhand.position.lerp(Vector3(-.028,.122,.025),pulse(p,.53,.615,.8,.95))
		"crank":
			var turn:=smoothstep(.07,.925,p)*TAU*(5 if i==26 else 10)
			v._set_rotation("crank",0,turn)
			v._offhand.position=v._offhand_rest.lerp(a.crank.transform*Vector3(.028,.065,0.),open)
			v._offhand.rotation.x=.26*sin(turn)
			v._offhand.rotation.z=PI*.5-open*1.24
		"siphon":
			var pressure:=pulse(p,.48,.55,.785,.85)
			var pump:=sin((p-.48)*TAU*12.)*.055*pressure
			a.pump.position.z+=pump
			v._set_rotation("valve",0,TAU*open)
			v._offhand.position=v._offhand_rest.lerp(Vector3(-.067,.018,-.3),open)
			v._offhand.position=v._offhand.position.lerp(Vector3(-.04,-.181,-.263),pulse(p,.18,.28,.39,.493))
			v._offhand.position=v._offhand.position.lerp(a.pump.position+Vector3(.02,.0,.067),pressure)
		"naval":
			for hand in 2:
				var t:=clampf((p-.432*hand)/.568,0.,1.)
				var lift:=pulse(t,0.,.23,.765,1.)
				var part:Node3D=a.naval_right if hand==0 else a.naval_left
				var sign_side:=1. if hand==0 else -1.
				part.position+=Vector3(-sign_side*.048,-.041,.014)*lift
				part.rotation+=Vector3(lift*(.69 if i!=32 else .23),sign_side*.25*lift,sign_side*.48*lift)
				v._set_rotation("naval_hammer_%d"%hand,0,.83*lift)
				if i==32:
					var drum:=a.get("naval_right_drum" if hand==0 else "naval_left_drum") as Node3D
					if drum:drum.rotation.z=TAU*smoothstep(.16,.84,t)
		"muzzle":
			var tip:Vector3=v._primary_muzzle
			if v.model_meta.has("volley_muzzles"):
				var barrel:=clampi(int((p-.4)/.42*7.),0,6)
				tip=v.model_meta.volley_muzzles[barrel]
			var pour:=pulse(p,.0,.088,.19,.278)
			a.powder.visible=pour>.02
			a.powder.position=tip+Vector3(.062-.036*pour,.157-.111*pour,-.037)
			a.powder.rotation.z=-.9*pour
			var rod:=pulse(p,.36,.442,.77,.854)
			var thrust:=sin(PI*clampf((p-.42)/.35,0.,1.)*(7. if i==36 else 2.))
			var rest:Transform3D=a.ramrod.get_meta("rest")
			a.ramrod.position=rest.origin.lerp(tip+Vector3(.0,.0,-absf(tip.z)*(.38-.35*thrust*thrust)),rod)
			a.ramrod.position.x+=.15*sin(PI*rod)
			a.ramrod.rotation.y=.76*sin(PI*rod)
			var lift:=pulse(p,0.,.097,.74,.922)
			v._offhand.position=v._offhand_rest.lerp(tip+Vector3(.043,.068,-.063),lift)
			v._offhand.position=v._offhand.position.lerp(a.ramrod.position+Vector3(.029,.018,-.064),rod)
			if p>.238 and p<.37:
				stage_prop(v,"Ball",tip+Vector3(.024,.083,-.079)*(1.-smoothstep(.245,.36,p)),Vector3.ZERO)
			v._set_rotation("frizzen",0,-.94*pulse(p,.05,.147,.837,.923))
			v._set_rotation("hammer",0,1.05*smoothstep(.83,.966,p))
		"break","topbreak","derringer":
			var hinge:=pulse(p,.095,.272,.791,.95)
			v._set_rotation("break",0,-hinge*(1.19 if i==10 else .84)+.033*close)
			v._set_rotation("latch",1,pulse(p,.0,.077,.85,.953)*.72)
			var slot:=clampi(int((p-.4)/.386*rounds),0,rounds-1)
			var port:=Vector3(.034 if slot==0 else -.034,.044,.024)
			if i==10:port=Vector3(0.,-.009+.033*slot,.025)
			if i==27:port=Vector3(.025 if slot%2 else -.025,.025+.05*floorf(slot/2.),.023)
			if i==34:port=Vector3(0,.05,.03)
			if i==12:
				var hinge_delta:Transform3D=a["break"].transform*(a["break"].get_meta("rest") as Transform3D).affine_inverse()
				for key in ["gate","ejector"]:
					if a.has(key):a[key].transform=hinge_delta*a[key].get_meta("rest")
				port=Vector3(.021,.067,-.028)
				v._set_rotation("cylinder",2,TAU*smoothstep(.38,.791,p))
			port=a["break"].transform*port
			if p>.247 and p<.395:
				var t:=smoothstep(.247,.395,p)
				stage_prop(v,"Case",port+Vector3(.15*t,.26*t-.37*t*t,.225*t),Vector3(-hinge+t*3.,0.,t*4.))
			feed(v,p,port,"Shotshell" if i==1 else "Slug" if i==34 else "Cartridge",rounds,.4,.786)
		"gate","pepperbox","capball":
			var step:=clampf((p-.157)/.676,0.,1.)*rounds
			var u:=step-floorf(step)
			v._set_rotation("cylinder",2,(floorf(step)+smoothstep(.69,.956,u))*TAU/capacity)
			v._set_rotation("gate",2,open*1.23)
			v._set_rotation("rammer",0,-.9*pulse(u,.31,.47,.53,.687)*open)
			if a.has("ejector"):a.ejector.position.z-=pulse(u,.02,.16,.18,.29)*.08*open
			v._set_rotation("hammer",0,.48*open+1.05*smoothstep(.823,.986,p))
			var port:=Vector3(.044,.061,-.042 if v._action=="gate" else -.148)
			if i==6:port=Vector3(.029,.055,-.29)
			feed(v,p,port,"Cartridge" if v._action=="gate" else "Ball",rounds,.157,.833)
		"snider","falling","lever":
			var lever:=pulse(p,.026,.166,.794,.946)
			if v._action=="lever":lever=pulse(p,.747,.855,.878,.98)
			v._set_rotation("lever",0,-lever*.914)
			if v._action=="snider":
				v._set_rotation("breech",2,-open*1.63)
				a.breech.position.x+=open*.036
			elif v._action=="falling":a.breech.position.y-=lever*.067
			else:a.breech.position.z+=lever*.063
			v._set_rotation("gate",2,open*.51)
			var port:=Vector3(.009,.098,-.106)
			if v._action=="lever":port=Vector3(.047,.045,-.079)
			if i==16:port=Vector3(.0,-.06,.37)
			feed(v,p,port,"Shotshell" if i==17 else "Cartridge",rounds,.133 if rounds>1 else .392,.751)
			if rounds==1 and p>.201 and p<.362:
				var t:=smoothstep(.201,.362,p)
				stage_prop(v,"Case",port+Vector3(.142*t,.4*t-.39*t*t,.17*t),Vector3(t*3.,t*6.,0.))
			v._set_rotation("hammer",0,1.05*smoothstep(.81,.963,p))
