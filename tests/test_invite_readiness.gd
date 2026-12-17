extends SceneTree
var failures:=0
class FakeDNS extends RefCounted:
	var cleared: Array[String]=[]
	var erased: Array[int]=[]
	var queries: Dictionary={}
	var next_id:=1
	var reject_queue:=false
	func clear_cache(host: String) -> void: cleared.append(host)
	func resolve_hostname_queue_item(host: String,_type: int) -> int:
		if reject_queue: return IP.RESOLVER_INVALID_ID
		var id:=next_id; next_id+=1
		queries[id]={"host":host,"status":IP.RESOLVER_STATUS_WAITING,"addresses":[]}; return id
	func get_resolve_item_status(id: int) -> int: return queries[id].status
	func get_resolve_item_addresses(id: int) -> Array: return queries[id].addresses
	func erase_resolve_item(id: int) -> void: erased.append(id); queries.erase(id)
class FakeCoop extends Node:
	var gateway: Node
	var status: String
	var connection_error: String
	var local_peer_id:=1
	var backup_host_requested:=false
	var finished:=0
	var failed:=0
	var local_money:=1234
	var local_powers: Dictionary={"wolf":3}
	func finish_host_transport() -> void: finished+=1
	func fail_connection(message: String) -> void:
		status=message; failed+=1; gateway.stop()
class InviteProbe extends "res://scripts/internet_invite.gd":
	var copies:=0
	var helper_alive:=true
	var backups:=0
	func start_backup(_now: int) -> void:
		backups+=1
		backup_at=0; backup_attempted=true
		backup_failed("Test backup unavailable.")
	func helper_running() -> bool: return helper_alive
	func copy_invite() -> void: copies+=1
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var invite:=InviteProbe.new(); var coop:=FakeCoop.new(); var dns:=FakeDNS.new()
	invite.coop=coop; invite.dns=dns; coop.gateway=invite
	invite.starting=true; invite.token="test-token"; invite.deadline=Time.get_ticks_msec()+invite.INVITE_READY_TIMEOUT_MS
	invite.begin_public_readiness("https://new-quick-tunnel.trycloudflare.com",0)
	check(invite.invite.is_empty() and coop.finished==0 and invite.copies==0,"Registered relay alone cannot advertise or copy an invite")
	invite.poll_public_readiness(100)
	var first: int=invite.resolver_id
	check(first>=0 and dns.cleared==["new-quick-tunnel.trycloudflare.com"],"Readiness starts a queued lookup and clears only its hostname cache")
	invite.poll_public_readiness(200)
	check(invite.invite.is_empty() and invite.starting and dns.queries.size()==1,"Pending lookup keeps gameplay unblocked and invite unpublished")
	dns.queries[first].status=IP.RESOLVER_STATUS_ERROR
	invite.poll_public_readiness(300)
	check(dns.erased.has(first) and coop.failed==0 and invite.invite.is_empty(),"Transient DNS failure is released without failing the session")
	invite.poll_public_readiness(2299)
	check(invite.resolver_id==IP.RESOLVER_INVALID_ID,"Failed lookups respect a two-second retry interval")
	invite.poll_public_readiness(2300)
	var second: int=invite.resolver_id
	check(second!=first and dns.cleared.size()==2,"Retry clears cached DNS failure before queueing again")
	dns.queries[second].status=IP.RESOLVER_STATUS_DONE
	invite.poll_public_readiness(2400)
	check(invite.invite.is_empty() and coop.finished==0,"DONE with zero addresses is not readiness")
	invite.poll_public_readiness(4400)
	var third: int=invite.resolver_id
	dns.queries[third].status=IP.RESOLVER_STATUS_DONE; dns.queries[third].addresses=["198.51.100.25"]
	invite.poll_public_readiness(4500)
	check(invite.invite=="https://new-quick-tunnel.trycloudflare.com#test-token" and not invite.starting,"Only a positive DNS result publishes the invite")
	check(coop.finished==1 and invite.copies==1 and dns.queries.is_empty(),"Readiness finalizes and copies once, releasing the resolver")
	invite._process(1)
	check(coop.finished==1 and invite.copies==1,"Later frames cannot publish a second invite")
	check(coop.local_money==1234 and coop.local_powers=={"wolf":3},"DNS readiness leaves the local run resources intact")
	invite.stop(); invite.starting=true; invite.token="cancelled"
	invite.begin_public_readiness("https://cancelled.trycloudflare.com"); invite.dns_retry_at=0; invite.poll_public_readiness(0)
	var cancelled: int=invite.resolver_id
	invite.stop(); invite._process(1)
	check(dns.erased.has(cancelled) and invite.resolver_id==IP.RESOLVER_INVALID_ID and invite.pending_public_url.is_empty() and invite.invite.is_empty() and not invite.starting,"Cancellation erases pending resolver and prevents stale publication")
	invite.starting=true; invite.begin_public_readiness("https://timeout.trycloudflare.com"); invite.dns_retry_at=0; invite.poll_public_readiness(0)
	var timed_out: int=invite.resolver_id
	invite.deadline=Time.get_ticks_msec()-1; invite._process(0)
	check(coop.failed==1 and dns.erased.has(timed_out) and invite.invite.is_empty(),"Startup deadline fails cleanly and releases its pending lookup")
	check(invite.INVITE_READY_TIMEOUT_MS==1800000 and invite.RELAY_STARTUP_TIMEOUT_MS==180000 and invite.DOWNLOAD_TIMEOUT_MS==180000,"DNS gets thirty minutes while download and relay registration remain bounded separately")
	invite.starting=true; invite.begin_public_readiness("https://queue-full.trycloudflare.com"); invite.dns_retry_at=0; dns.reject_queue=true
	invite.poll_public_readiness(10)
	check(invite.resolver_id==IP.RESOLVER_INVALID_ID and invite.dns_retry_at==2010 and coop.failed==1,"Temporarily full resolver queue retries without blocking or failing")
	invite.stop(); dns.reject_queue=false; invite.starting=true; invite.token="late-token"
	var failures_before: int=coop.failed
	var finished_before: int=coop.finished
	invite.begin_public_readiness("https://delayed-public-address.trycloudflare.com",200000)
	check(invite.deadline==200000+1800000,"DNS budget starts when registration is recognized, independent of earlier startup time")
	invite.process_startup(380001)
	check(invite.starting and coop.failed==failures_before and invite.invite.is_empty(),"Registered relay stays alive beyond the former three-minute DNS timeout")
	check("3:00 elapsed / 30:00 limit" in coop.status and "Keep playing locally" in coop.status,"Pending status shows actual elapsed time, limit and continued local play")
	var delayed: int=invite.resolver_id
	dns.queries[delayed].status=IP.RESOLVER_STATUS_ERROR
	invite.process_startup(380002); invite.process_startup(382002)
	var delayed_retry: int=invite.resolver_id
	dns.queries[delayed_retry].status=IP.RESOLVER_STATUS_DONE; dns.queries[delayed_retry].addresses=["198.51.100.27"]
	invite.process_startup(1125000)
	check(coop.finished==finished_before+1 and invite.invite.ends_with("#late-token") and not invite.starting,"DNS success fifteen minutes into the wait still completes hosting normally")
	check(coop.local_money==1234 and coop.local_powers=={"wolf":3},"Long DNS wait never resets the existing local run")
	invite.stop(); invite.starting=true; invite.begin_public_readiness("https://long-timeout.trycloudflare.com",1000)
	invite.process_startup(1801000)
	check(invite.starting and coop.failed==failures_before,"Readiness remains pending through the full thirty-minute budget")
	invite.process_startup(1801001)
	check(coop.failed==failures_before+1 and "30 minutes" in coop.status and not invite.starting and dns.queries.is_empty(),"Thirty-minute DNS expiry fails cleanly with its specific reason")
	invite.starting=true; invite.startup_phase="opening"; invite.phase_started_at=100; invite.deadline=180100
	invite.process_startup(180101)
	check(coop.failed==failures_before+2 and "three minutes" in coop.status,"Unregistered relay startup still times out after three minutes")
	# Read the helper's actual JSON log format without starting a public relay.
	invite.starting=true; invite.helper_pid=2147483647; invite.helper_alive=true; invite.helper_check_at=0
	invite.startup_phase="opening"; invite.phase_started_at=0; invite.deadline=180000
	var fixture_path: String="user://invite_log_test_%d.log"%OS.get_process_id()
	invite.log_path=fixture_path
	var fixture:=FileAccess.open(fixture_path,FileAccess.WRITE)
	fixture.store_string('{"message":"| https://maple-snow-example-forest.trycloudflare.com |"}\n{"message":"Registered tunnel connection"}\n'); fixture.close()
	invite.process_startup(1000)
	check(invite.pending_hostname=="maple-snow-example-forest.trycloudflare.com" and invite.deadline==1801000,"JSON helper log preserves full hostname and starts a fresh DNS budget")
	invite.process_startup(2000)
	var abandoned: int=invite.resolver_id
	invite.helper_alive=false; invite.process_startup(3000)
	check(coop.failed==failures_before+3 and "helper stopped" in coop.status and dns.erased.has(abandoned) and not invite.starting,"Exited relay helper fails promptly and releases pending DNS")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture_path))
	var paths: Dictionary={}
	for i in 100: paths[invite.new_session_log_path()]=true
	check(paths.size()==100 and paths.keys().all(func(path): return str(OS.get_process_id()) in path),"Session logs use process identity and fresh random suffixes to prevent stale cross-process matches")
	invite.stop()
	invite.starting=true; invite.listen_port=50000; invite.helper_alive=true
	invite.begin_public_readiness("https://delayed-example.trycloudflare.com",1000)
	invite.backup_at=1000+invite.AUTO_BACKUP_MS
	invite.process_startup(8999)
	check(invite.backups==0 and invite.starting,"automatic backup does not start before the eight-second threshold")
	invite.process_startup(9000)
	check(invite.backups==1 and invite.starting and invite.pending_hostname=="delayed-example.trycloudflare.com","backup failure leaves the same Cloudflare request running")
	invite.process_startup(9100)
	check(invite.backups==1,"automatic backup does not retry every frame")
	invite.host_backup()
	check(invite.backups==2 and coop.backup_host_requested,"P1 can retry the backup immediately while DNS is pending")
	invite.stop()
	invite.process_startup(9999999)
	check(not invite.starting and invite.backups==2 and dns.queries.is_empty() and invite.backup_at==0,"cancelling clears DNS and disarms automatic retries")
	invite.starting=true; invite.listen_port=50000
	invite.cloudflare_failed("Primary startup failed.")
	check(invite.backups==3 and not invite.starting and "Test backup unavailable" in coop.status,"immediate primary failure tries the backup and exits cleanly if neither works")
	invite.free(); coop.free()
	print("INVITE_READINESS failures=",failures); quit(1 if failures else 0)
