extends SceneTree
const Fixtures=preload("res://tests/test_pumpkin_man.gd")
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func barrier(parent: Node3D,p: Vector3,size: Vector3) -> StaticBody3D:
	var body:=StaticBody3D.new(); body.collision_layer=1; parent.add_child(body); body.position=p
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=size; shape.shape=box; body.add_child(shape); return body
func run() -> void:
	var catalog=preload("res://scripts/campaign_catalog.gd")
	for hunters in range(1,5):
		var job: Dictionary=catalog.wave(30,hunters)
		check(job.kill.get("headless_horseman",0)==1 and catalog.total(job)==31,"one required Horseman for %d hunters alongside existing finale"%hunters)
	var game=Fixtures.Game.new(); root.add_child(game)
	barrier(game,Vector3(0,-.5,0),Vector3(200,1,200))
	var boss=preload("res://scripts/headless_horseman.gd").new(); boss.game=game; game.add_child(boss)
	boss.set_physics_process(false); boss.position=Vector3(0,0,-7); boss.warning=0; boss.cooldown=0
	await physics_frame; await physics_frame
	check(boss.species=="headless_horseman" and boss.health==2400,"final boss has mounted identity and 2400 HP")
	check(boss.model.get_child(0).joints.head.get_child_count()==0,"rider has no head geometry")
	check(boss.find_children("*","Area3D",true,false).size()==1,"mounted hit area replaces inherited human and pumpkin hit areas")
	var start: Vector3=boss.position
	check(boss.begin_rush_warning(game.player),"boss begins visible sword warning")
	boss._physics_process(1.0)
	check(boss.position==start and game.health==100 and boss.attack_windup>0,"warning gives player 1.4 seconds before moving or damaging")
	var heading: Vector3=boss.rush_direction
	game.player.position.x=4
	boss._physics_process(.41)
	check(boss.rush_left==10 and boss.position==start,"mounted gallop starts with ten metre budget")
	boss._physics_process(.25)
	check(boss.rush_direction==heading and is_equal_approx(boss.position.z,-5),"gallop locks its direction and moves at eight metres per second")
	for i in 5: boss._physics_process(.25)
	check(game.health==100 and boss.recovery_left>0,"sidestep avoids boss attack and produces recovery opening")
	game.player.position=Vector3.ZERO; boss.position=Vector3(0,0,-4); boss.recovery_left=0
	boss.begin_rush_warning(game.player); boss._physics_process(1.41); boss._physics_process(.5)
	check(game.health==68 and boss.rush_hit,"mounted contact deals 32 damage once")
	boss.try_swept_hit(Vector3(0,0,-1),Vector3(0,0,1))
	check(game.health==68,"repeat contact cannot double-hit a hunter")
	var wall:=barrier(game,Vector3(0,1.7,-2),Vector3(10,3.4,.1))
	await physics_frame; await physics_frame
	boss.position=Vector3(0,0,-6); boss.attack_victim=game.player; boss.rush_direction=Vector3.BACK; boss.rush_left=10; boss.rush_hit=false
	boss.advance_rush(1)
	check(boss.position.z< -3.4 and game.health==68 and boss.rush_left==0,"whole mounted body stops at a wall even during long physics frame")
	wall.queue_free(); await physics_frame
	boss.position=Vector3(0,0,-4); boss.recovery_left=0; boss.begin_rush_warning(game.player)
	game.player.position.x=71; boss._physics_process(.1)
	check(boss.attack_windup==0 and boss.rush_left==0,"entering shelter cancels Horseman charge")
	game.player.position=Vector3.ZERO; boss.begin_rush_warning(game.player)
	game.coop.guest=true; start=boss.position; boss._physics_process(2)
	check(boss.position==start and boss.attack_windup==1.4,"client replica never simulates boss attacks")
	game.coop.guest=false; boss.cancel_attack()
	var report: Dictionary=boss.receive_ballistic_hit(100,boss.position+Vector3.UP*2.0,Vector3.BACK,"head",1,4,2)
	check(boss.health==2300 and report.organs.is_empty() and not report.instant_fatal,"armor hit has no phantom human head or heart critical")
	boss.damage(3000,true); await process_frame
	check(boss.dead and game.campaign.kills==1 and game.kill_board.kills==1,"boss death enters normal authoritative objective and kill accounting")
	boss.damage(3000,true)
	check(game.campaign.kills==1,"boss corpse cannot count twice")
	game.queue_free(); await process_frame; await process_frame
	print("HEADLESS HORSEMAN failures=",failures); quit(1 if failures else 0)
