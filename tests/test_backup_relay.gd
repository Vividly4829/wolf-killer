extends SceneTree
## Use --live for one disposable public relay and an encrypted round trip.
const Host=preload("res://scripts/backup_relay.gd")
const Guest=preload("res://scripts/relay_guest.gd")
const Tunnel=preload("res://scripts/local_tunnel.gd")
const Invite=preload("res://scripts/internet_invite.gd")
var failures:=0
var host=Host.new()
var guest=Guest.new()

func _initialize() -> void: run.call_deferred()
func check(ok: bool,label: String) -> bool:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
	return ok

func run() -> void:
	var key: String=Crypto.new().generate_random_bytes(24).hex_encode()
	var cert_pin: String=key.sha256_text()
	var link:="https://example-backup.loca.lt#"+key+"."+cert_pin
	check(Invite.invite_host(link)=="example-backup.loca.lt","full backup link accepts a session secret and certificate pin")
	check(Invite.invite_host("https://example-one.trycloudflare.com#"+key)=="example-one.trycloudflare.com","existing Cloudflare invites still parse")
	for invalid in [link.left(-1),link.get_slice(".",0),link.replace("https://","http://"),link.replace("loca.lt","loca.lt.example.com"),link.replace("example-backup","guest@host"),link.replace("#","/bad#"),link.replace(cert_pin,"!"+cert_pin.substr(1)),link.replace("loca.lt","trycloudflare.com")]:
		check(Invite.invite_host(invalid).is_empty(),"malformed, untrusted or incomplete invite rejected")
	var allocation:={"url":"https://test-subdomain.loca.lt","id":"test-subdomain","max_conn_count":2,"port":42123}
	check(Tunnel._validated_allocation(allocation).get("capacity")==2,"respect available public stream count")
	for override in [{"url":"https://test-subdomain.loca.lt.invalid"},{"url":"http://test-subdomain.loca.lt"},{"id":"wrong-id"},{"port":80},{"port":65536},{"port":2020.5},{"max_conn_count":0}]:
		check(Tunnel._validated_allocation(allocation.merged(override,true)).is_empty(),"reject invalid allocation before connecting")
	var pending=Tunnel.new()
	root.add_child(pending)
	pending._running=true; pending._attempts=1
	pending._allocated(HTTPRequest.RESULT_SUCCESS,503,PackedStringArray(),PackedByteArray(),pending._epoch)
	check(pending._retry_at>Time.get_ticks_msec() and pending.error.is_empty(),"transient relay failure schedules a bounded retry")
	pending.stop()
	check(pending._retry_at==0 and not pending.is_processing(),"cancellation clears scheduled allocation retries")
	pending._running=true; pending._attempts=3
	pending._allocated(HTTPRequest.RESULT_SUCCESS,503,PackedStringArray(),PackedByteArray(),pending._epoch)
	check("503" in pending.error and not pending._running,"persistent provider failure stops after three requests")
	pending.queue_free()
	var wrong=Guest.new()
	wrong.fingerprint=cert_pin
	wrong.accept_certificate("substituted certificate")
	check(not wrong.error.is_empty() and not wrong.peer and not wrong.listener,"tampered certificate rejected before game authentication")
	if "--live" in OS.get_cmdline_user_args(): await live()
	guest.stop(); host.stop()
	await process_frame; await process_frame
	print("BACKUP_RELAY failures=",failures)
	quit(1 if failures else 0)

func live() -> void:
	var initial:=Time.get_ticks_msec()
	host.start(root,initial)
	while host.endpoint.is_empty() and host.error.is_empty() and Time.get_ticks_msec()-initial<60000:
		host.poll(Time.get_ticks_msec())
		await process_frame
	if not check(not host.endpoint.is_empty(),"independent public route passed encrypted preflight in %d ms"%(Time.get_ticks_msec()-initial)):
		print("Hosting diagnostic ",host.error)
		return
	guest.start(host.endpoint,host.fingerprint)
	var payload:=Crypto.new().generate_random_bytes(32768)
	var sent:=false; var received:=false
	var end:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<end:
		host.poll(Time.get_ticks_msec()); host.server.poll(); guest.poll()
		if not guest.error.is_empty():
			print("Guest diagnostic ",guest.error); break
		if guest.peer:
			guest.peer.poll()
			if not sent and guest.peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
				guest.peer.set_target_peer(1)
				sent=guest.peer.put_packet(payload)==OK
			if guest.peer.get_available_packet_count()>0:
				received=guest.peer.get_packet()==payload
				break
		if host.server.get_available_packet_count()>0:
			var id: int=host.server.get_packet_peer()
			var packet: PackedByteArray=host.server.get_packet()
			host.server.set_target_peer(id)
			host.server.put_packet(packet)
		await process_frame
	check(sent and received,"public host and fresh guest exchange 32 KiB over pinned TLS")
	guest.stop()
	var closed_at:=Time.get_ticks_msec()
	while not host.links.is_empty() and Time.get_ticks_msec()-closed_at<5000:
		host.poll(Time.get_ticks_msec()); host.server.poll()
		await process_frame
	check(host.links.is_empty(),"guest departure releases the public stream")
