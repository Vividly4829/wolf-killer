extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,text: String) -> void:
	print("PASS " if ok else "FAIL ",text)
	if not ok: failures+=1
func run() -> void:
	var first=preload("res://scripts/main.gd").new()
	first.progress.save_path="user://wallet_host_%d.cfg"%OS.get_process_id()
	first.progress.money=1750; first.progress.resume_level=8; first.progress.resume_players=2; first.progress.save_progress()
	root.add_child(first)
	var second=preload("res://scripts/progress_store.gd").new()
	second.save_path="user://wallet_guest_%d.cfg"%OS.get_process_id(); second.money=2500; second.save_progress()
	var session=preload("res://scripts/split_session.gd").new(); session.secondary_save_path=second.save_path; root.add_child(session)
	await session.launch(first,2,true)
	var host=session.games[0]; var guest=session.games[1]
	for game in session.games: game.set_process(false); game.campaign.set_process(false); game.player.set_physics_process(false)
	check(host.level==8 and guest.level==8,"continue resumes the host level in both viewports")
	check(host.progress.money==1750 and guest.progress.money==2500,"different saved wallets survive split-screen launch")
	guest.progress.owned.assign([0,15,37]); guest.progress.stowed.assign([15]); guest.current_weapon=37
	guest._apply_health_damage(10000)
	check(host.coop.revive_seconds_left(2)>59,"Downed teammate starts a sixty-second rescue window")
	host.coop.clock+=60
	check(host.coop.revive_seconds_left(2)==0 and not host.coop.revive_teammate(1,2),"Free teammate rescue expires at sixty seconds")
	host.coop.receive_local("report_down",[host.coop.generation,guest.coop.revive_revision],2)
	check(host.coop.revive_seconds_left(2)==0,"Repeated down report does not extend the rescue window")
	host.coop._process(.2)
	check(guest.coop.revive_seconds_left(2)==0,"Expired rescue window reaches the downed client")
	guest.paid_revive()
	check(guest.health==10 and guest.progress.money==1500 and host.coop.avatars[2].health==10,"guest pays own wallet and host confirms revive")
	check(host.progress.money==1750,"guest revive never charges host")
	check(guest.progress.owned.is_empty() and guest.progress.stowed.is_empty() and guest.copy_magazines.is_empty(),"Paid revival removes every owned and stowed weapon")
	check(guest.current_ammo()==0 and guest.current_reserve()==0 and not guest.player.weapon.visible,"Paid revival presents an unarmed hunter")
	check(not guest.world.is_safe_position(guest.player.position) and guest.world.nav.nearest(guest.player.position.x,guest.player.position.z,1)>=0,"Paid guest revives outside on walkable terrain")
	check(host.coop.avatars[2].weapon_index==-1 and not is_instance_valid(host.coop.avatars[2].weapon),"Host sees the paid guest unarmed")
	var restored=preload("res://scripts/progress_store.gd").new(); restored.save_path=guest.progress.save_path; restored.load_progress()
	check(restored.owned.is_empty(),"Reloading save cannot restore the lost starter weapon")
	guest.reload_weapon(); guest.fire_cooldown=0; guest.fire_weapon()
	check(guest.reload_left==0 and guest.current_ammo()==0,"Unarmed hunter cannot reload or fire")
	guest.set_mode("shop"); guest.hud.shop_selection=0; guest.hud.refresh_panel()
	check(not guest.hud._shop_buttons.purchase.disabled,"Unarmed hunter can buy a replacement musket")
	guest.set_mode("playing")
	guest.paid_revive(); check(guest.progress.money==1500,"repeated request cannot double charge")
	host._apply_health_damage(10000); guest._apply_health_damage(10000)
	check(host.mode=="dead" and guest.mode=="dead","team wipe enters defeat for both")
	guest.paid_revive()
	check(guest.health==10 and guest.progress.money==500 and host.level==8 and host.mode=="waiting","paid guest revive reopens wiped round")
	host.paid_revive()
	check(host.health==10 and host.progress.money==750 and host.level==8,"host paid revive returns to same round")
	check(host.progress.owned.is_empty() and not host.world.is_safe_position(host.player.position),"Host also loses all weapons and revives outside")
	guest._apply_health_damage(10000)
	var funds: int=guest.progress.money; guest.paid_revive()
	check(guest.health==0 and guest.progress.money==funds and not guest.coop.paid_revive_pending,"Insufficient funds cannot trigger paid revival")
	for game in session.games: game.save_checkpoint()
	second.load_progress(); check(second.money==500 and second.resume_level==8 and second.resume_players==2,"guest wallet and checkpoint persist independently")
	host.coop.clock+=61
	host.level=9; host.begin_rest(); host.coop._process(.2)
	check(guest.health==0 and host.coop.avatars[2].health==0 and guest.mode=="waiting","Round recovery cannot bypass an expired rescue deadline")
	check(not host.coop.revive_teammate(1,2),"Expired teammate still requires payment after the round changes")
	if "--capture" in OS.get_cmdline_user_args():
		await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/paid-revive-split.png")
	session.queue_free(); await process_frame
	print("COOP_WALLET_REVIVE failures=",failures); quit(1 if failures else 0)
