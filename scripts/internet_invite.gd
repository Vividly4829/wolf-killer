extends Node
## Optional, account-free public playtest relay. No inbound public listener.
const VERSION:="2026.9.1"
const URL:="https://github.com/cloudflare/cloudflared/releases/download/2026.9.1/cloudflared-windows-amd64.exe"
const SHA:="2837888cc0f5d58f15b6dc478376de90b4d3ba5241c7947455d1e0a0df429712"
const BackupRelay = preload("res://scripts/backup_relay.gd")
const RelayGuest = preload("res://scripts/relay_guest.gd")
const AUTO_BACKUP_MS := 8000
var backup := BackupRelay.new()
var auto_backup := true
var backup_at := 0
var backup_attempted := false
var backup_error := ""
var listen_port := 0
var provider := ""
var guest: RefCounted
var coop: Node
var helper_pid:=-1
var invite:=""
var token:=""
var helper_path:="user://relay/cloudflared-2026.9.1.exe"
var log_path:=""
var starting:=false
var deadline:=0
var request: HTTPRequest
var download_path := ""
var epoch:=0
const DOWNLOAD_TIMEOUT_MS := 180000
const RELAY_STARTUP_TIMEOUT_MS := 180000
const INVITE_READY_TIMEOUT_MS := 1800000
var startup_phase := ""
var phase_started_at := 0
var last_status_second := -1
var helper_check_at := 0
const DNS_RETRY_MS := 2000
var dns: Object = IP
var pending_public_url := ""
var pending_hostname := ""
var resolver_id := IP.RESOLVER_INVALID_ID
var dns_retry_at := 0
func _ready() -> void:
	coop.multiplayer.peer_authenticating.connect(auth_begin)
	coop.multiplayer.peer_authentication_failed.connect(func(_id):
		if not coop.server() and coop.active: coop.fail_connection("Invite authentication failed or session is full. Ask the host for a fresh invite."))
func stop() -> void:
	if guest: guest.stop(); guest=null
	backup.stop()
	backup_at=0; backup_attempted=false; backup_error=""; listen_port=0; provider=""
	stop_cloudflare()
	starting=false; invite=""; token=""
	startup_phase=""; phase_started_at=0; last_status_second=-1; helper_check_at=0; deadline=0

func stop_cloudflare() -> void:
	epoch+=1
	clear_pending_resolution()
	if is_instance_valid(request): request.cancel_request(); request.queue_free(); request=null
	if not download_path.is_empty() and FileAccess.file_exists(download_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(download_path))
	download_path=""
	if helper_pid>0 and OS.is_process_running(helper_pid): OS.kill(helper_pid)
	helper_pid=-1
func _exit_tree() -> void: stop()
func host() -> void:
	start_host(false)

func host_backup() -> void:
	if starting:
		coop.backup_host_requested=true
		if not backup.tunnel:
			start_backup(Time.get_ticks_msec())
		return
	start_host(true)

func start_host(backup_only: bool) -> void:
	if not coop.prepare_host_transport(): return
	coop.connection_error=""
	coop.requested_host=true; coop.internet_host_requested=true
	coop.backup_host_requested=backup_only
	coop.game.set_mode("paused" if coop.local_peer_id==1 else "connecting"); coop.status="Preparing experimental internet invite..."
	starting=true; startup_phase="preparing"; phase_started_at=Time.get_ticks_msec(); last_status_second=-1
	deadline=phase_started_at+DOWNLOAD_TIMEOUT_MS
	if coop.local_peer_id==1: coop.game.hud.refresh_panel() # Expose cancellation during download and tunnel startup.
	token=Crypto.new().generate_random_bytes(24).hex_encode()
	configure_auth()
	if backup_only:
		startup_phase="backup"
		start_backup(phase_started_at)
		return
	if auto_backup: backup_at=phase_started_at+AUTO_BACKUP_MS
	start_cloudflare()

func start_cloudflare() -> void:
	var peer:=WebSocketMultiplayerPeer.new()
	peer.handshake_timeout=15.0
	var result:=ERR_CANT_CREATE
	listen_port=0
	for attempt in 12:
		listen_port=randi_range(30000,55000); result=peer.create_server(listen_port,"127.0.0.1")
		if result==OK: break
	if result!=OK: cloudflare_failed("Could not create local relay listener."); return
	coop.activate_host_transport(peer)
	var current:=epoch
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://relay"))
	if not FileAccess.file_exists(helper_path) or FileAccess.get_sha256(helper_path)!=SHA:
		startup_phase="downloading"; update_startup_status(Time.get_ticks_msec())
		download_path=helper_path+"."+Crypto.new().generate_random_bytes(8).hex_encode()+".part"
		request=HTTPRequest.new(); add_child(request); request.download_file=download_path; request.timeout=150
		if request.request(URL)!=OK: cloudflare_failed("Relay download could not start."); return
		var download_result: Array=await request.request_completed
		if current!=epoch: return
		if download_result[0]!=HTTPRequest.RESULT_SUCCESS or download_result[1]!=200 or FileAccess.get_sha256(download_path)!=SHA:
			cloudflare_failed("Relay download failed verification. Please retry with an internet connection."); return
		var renamed:=DirAccess.rename_absolute(ProjectSettings.globalize_path(download_path),ProjectSettings.globalize_path(helper_path))
		if renamed!=OK: cloudflare_failed("The verified relay download could not be installed. Please retry."); return
		request.queue_free(); request=null; download_path=""
	if current!=epoch: return
	log_path=new_session_log_path()
	var fresh_log:=FileAccess.open(log_path,FileAccess.WRITE)
	if not fresh_log: cloudflare_failed("Could not create the relay session log."); return
	fresh_log.close()
	helper_pid=OS.create_process(ProjectSettings.globalize_path(helper_path),["tunnel","--no-autoupdate","--protocol","http2","--url","http://127.0.0.1:%d"%listen_port,"--logfile",ProjectSettings.globalize_path(log_path)],false)
	if helper_pid<=0: cloudflare_failed("Could not launch the relay helper."); return
	startup_phase="opening"; phase_started_at=Time.get_ticks_msec(); last_status_second=-1
	deadline=phase_started_at+RELAY_STARTUP_TIMEOUT_MS; update_startup_status(phase_started_at)

func cloudflare_failed(message: String) -> void:
	if not starting: return
	stop_cloudflare()
	if listen_port>0 and (auto_backup or backup_attempted):
		startup_phase="backup"; last_status_second=-1; phase_started_at=Time.get_ticks_msec()
		if not backup_attempted: start_backup(phase_started_at)
		elif not backup.tunnel: coop.fail_connection(message+" "+backup_error)
		return
	coop.fail_connection(message)

func start_backup(now: int) -> void:
	backup_at=0; backup_attempted=true; last_status_second=-1; backup_error=""
	backup.start(self,now)
	if not backup.error.is_empty(): backup_failed(backup.error)
	else: update_startup_status(now)

func backup_failed(message: String) -> void:
	backup.stop()
	backup_error=message; last_status_second=-1
	if startup_phase=="backup": coop.fail_connection(message)

func poll_backup(now: int) -> void:
	if backup_at>0 and now>=backup_at: start_backup(now)
	if not backup.tunnel: return
	backup.poll(now)
	if not backup.error.is_empty():
		backup_failed(backup.error)
		return
	if not backup.endpoint.is_empty():
		publish_invite(backup.endpoint,true)

func publish_invite(url: String,via_backup: bool) -> void:
	if not starting: return
	starting=false; backup_at=0; startup_phase=""
	if via_backup:
		stop_cloudflare()
		if coop.network_hosting(): coop.multiplayer.multiplayer_peer.close()
		coop.activate_host_transport(backup.server)
	else:
		backup.stop()
		clear_pending_resolution()
	provider="BACKUP" if via_backup else "CLOUDFLARE"
	invite=url+"#"+token+("."+backup.fingerprint if via_backup else "")
	coop.finish_host_transport()
	copy_invite()

func configure_auth() -> void:
	coop.multiplayer.auth_timeout=15
	coop.multiplayer.server_relay=false
	coop.multiplayer.auth_callback=authenticate
func auth_begin(id: int) -> void:
	if token.is_empty(): return
	if coop.server() and not coop.can_accept_network_peer(id): coop.multiplayer.disconnect_peer(id); return
	coop.multiplayer.send_auth(id,("wolf-island-v1" if coop.server() else token).to_utf8_buffer())
func authenticate(id: int,data: PackedByteArray) -> void:
	if data==(token if coop.server() else "wolf-island-v1").to_utf8_buffer() and not token.is_empty() and (not coop.server() or coop.can_accept_network_peer(id)): coop.multiplayer.complete_auth(id)
	else: coop.multiplayer.disconnect_peer(id)
static func invite_host(link: String) -> String:
	var parts:=link.strip_edges().split("#")
	if parts.size()!=2 or not (parts[0].begins_with("https://") or parts[0].begins_with("wss://")): return ""
	var host_name: String=parts[0].trim_prefix("https://").trim_prefix("wss://").trim_suffix("/")
	var key_pattern:=RegEx.new()
	var relay:=RelayGuest.valid_endpoint("https://"+host_name)
	key_pattern.compile("^[a-f0-9]{48}"+("[.][a-f0-9]{64}" if relay else "")+"$")
	if not key_pattern.search(parts[1]): return ""
	var primary:=RegEx.new()
	primary.compile("^[a-z0-9][a-z0-9-]{0,62}[.]trycloudflare[.]com$")
	return host_name if primary.search(host_name) or relay else ""

func join_invite(link: String) -> void:
	coop.connection_error=""
	var host_name:=invite_host(link)
	if host_name.is_empty():
		coop.fail_connection("Paste the full Wolf Island invite, including its # code."); return
	var code:=link.strip_edges().get_slice("#",1)
	token=code.get_slice(".",0); configure_auth()
	coop.status="Joining internet session..."; coop.awaiting_spawn=true; coop.join_deadline=Time.get_ticks_msec()+60000
	coop.game.set_mode("connecting")
	if RelayGuest.valid_endpoint("https://"+host_name):
		guest=RelayGuest.new()
		guest.start("https://"+host_name,code.get_slice(".",1))
		return
	var peer:=WebSocketMultiplayerPeer.new()
	peer.handshake_timeout=15.0
	var result:=peer.create_client("wss://"+host_name)
	if result!=OK: coop.fail_connection("Could not open the invite: "+error_string(result)); return
	coop.multiplayer.multiplayer_peer=peer; coop.active=true

func copy_invite() -> void:
	if not invite.is_empty():
		DisplayServer.clipboard_set(invite); coop.game.show_notice("Invite copied. Friends paste it into JOIN in the same game version.",6)
func clear_pending_resolution() -> void:
	if resolver_id!=IP.RESOLVER_INVALID_ID: dns.erase_resolve_item(resolver_id)
	resolver_id=IP.RESOLVER_INVALID_ID
	pending_public_url=""; pending_hostname=""; dns_retry_at=0
func begin_public_readiness(url: String,now: int = -1) -> void:
	if now<0: now=Time.get_ticks_msec()
	pending_public_url=url
	pending_hostname=url.trim_prefix("https://")
	startup_phase="dns"; phase_started_at=now; last_status_second=-1
	deadline=now+INVITE_READY_TIMEOUT_MS; dns_retry_at=now
	update_startup_status(now)
func new_session_log_path() -> String:
	return "user://relay/session-%d-%d-%s.log"%[OS.get_process_id(),Time.get_ticks_msec(),Crypto.new().generate_random_bytes(8).hex_encode()]
func helper_running() -> bool:
	return OS.is_process_running(helper_pid)
func update_startup_status(now: int) -> void:
	var elapsed:=maxi(0,(now-phase_started_at)/1000)
	if elapsed==last_status_second: return
	last_status_second=elapsed
	var clock_text: String="%d:%02d"%[elapsed/60,elapsed%60]
	if startup_phase=="dns":
		coop.status="Cloudflare address pending / %s elapsed / 30:00 limit. "%clock_text
		coop.status+="Keep playing locally or close online access." if coop.local_peer_id==1 else "You can cancel and retry later."
	elif startup_phase=="opening":
		coop.status="Connecting Cloudflare relay / %s elapsed / 3:00 limit..."%clock_text
	elif startup_phase=="downloading":
		coop.status="Downloading internet relay (55 MB, first host only) / %s elapsed..."%clock_text
	elif startup_phase=="backup":
		coop.status="Opening backup relay / %s elapsed"%clock_text
	if startup_phase!="backup":
		if backup.tunnel: coop.status+=" Checking backup relay..."
		elif not backup_error.is_empty(): coop.status+=" "+backup_error
		elif backup_at>0: coop.status+=" Backup in %ds."%maxi(1,ceili((backup_at-now)/1000.0))
func poll_public_readiness(now: int) -> void:
	if resolver_id==IP.RESOLVER_INVALID_ID:
		if now<dns_retry_at: return
		# Failed lookups are cached. Quick-tunnel DNS can be delayed for many minutes;
		# refresh only this hostname before each nonblocking retry.
		dns.clear_cache(pending_hostname)
		resolver_id=dns.resolve_hostname_queue_item(pending_hostname,IP.TYPE_ANY)
		dns_retry_at=now+DNS_RETRY_MS
		return
	var state: int=dns.get_resolve_item_status(resolver_id)
	if state==IP.RESOLVER_STATUS_WAITING: return
	var resolved: bool=state==IP.RESOLVER_STATUS_DONE and not dns.get_resolve_item_addresses(resolver_id).is_empty()
	dns.erase_resolve_item(resolver_id); resolver_id=IP.RESOLVER_INVALID_ID
	if not resolved:
		dns_retry_at=now+DNS_RETRY_MS
		return
	publish_invite(pending_public_url,false)
func _process(_delta: float) -> void:
	var now:=Time.get_ticks_msec()
	if guest:
		guest.poll()
		if not guest.error.is_empty(): coop.fail_connection(guest.error)
		elif guest.peer and not coop.active:
			coop.multiplayer.multiplayer_peer=guest.peer
			coop.active=true
	elif starting: process_startup(now)
	elif provider=="CLOUDFLARE" and now>=helper_check_at:
		helper_check_at=now+1000
		if not helper_running(): coop.fail_connection("Cloudflare disconnected. Reopen hosting or use the backup relay.")
	elif provider=="BACKUP":
		backup.poll(now)
		if not backup.error.is_empty():
			var message:=backup.error
			coop.fail_connection(message)
func process_startup(now: int) -> void:
	if not starting: return
	poll_backup(now)
	if not starting: return
	if startup_phase=="backup":
		update_startup_status(now)
		return
	if helper_pid>0 and now>=helper_check_at:
		helper_check_at=now+1000
		if not helper_running():
			cloudflare_failed("The internet relay helper stopped before its invite was ready. Retry hosting.")
			return
	if now>deadline:
		var reason: String="Cloudflare did not publish the invite address within 30 minutes. Please try hosting again later." if startup_phase=="dns" else ("Relay download timed out. Please retry with an internet connection." if startup_phase=="downloading" else "The internet relay did not connect within three minutes. Retry hosting.")
		cloudflare_failed(reason)
		return
	update_startup_status(now)
	if not pending_public_url.is_empty():
		poll_public_readiness(now)
		return
	if helper_pid<=0 or not FileAccess.file_exists(log_path): return
	var log:=FileAccess.get_file_as_string(log_path)
	var pattern:=RegEx.new(); pattern.compile("https://[a-z0-9-]+\\.trycloudflare\\.com")
	var found:=pattern.search(log)
	if found and "Registered tunnel connection" in log:
		begin_public_readiness(found.get_string(),now)
