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
	var finished:=0
	var failed:=0
	var local_money:=1234
	var local_powers: Dictionary={"wolf":3}
	func finish_host_transport() -> void: finished+=1
	func fail_connection(message: String) -> void:
		status=message; failed+=1; gateway.stop()
class InviteProbe extends "res://scripts/internet_invite.gd":
	var copies:=0
	func copy_invite() -> void: copies+=1
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var invite:=InviteProbe.new(); var coop:=FakeCoop.new(); var dns:=FakeDNS.new()
	invite.coop=coop; invite.dns=dns; coop.gateway=invite
	invite.starting=true; invite.token="test-token"; invite.deadline=Time.get_ticks_msec()+invite.INVITE_READY_TIMEOUT_MS
	invite.begin_public_readiness("https://new-quick-tunnel.trycloudflare.com"); invite.dns_retry_at=0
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
	check(invite.INVITE_READY_TIMEOUT_MS==180000,"Invite readiness has a bounded three-minute startup budget")
	invite.starting=true; invite.begin_public_readiness("https://queue-full.trycloudflare.com"); invite.dns_retry_at=0; dns.reject_queue=true
	invite.poll_public_readiness(10)
	check(invite.resolver_id==IP.RESOLVER_INVALID_ID and invite.dns_retry_at==2010 and coop.failed==1,"Temporarily full resolver queue retries without blocking or failing")
	invite.free(); coop.free()
	print("INVITE_READINESS failures=",failures); quit(1 if failures else 0)
