
extends Node
const Rules = preload("res://scripts/core/match_rules.gd")

const Characters = preload("res://scripts/pho_hoi/identity.gd")
const TunnelManager = preload("res://scripts/network/cloudflare_manager.gd")
const OnlineCheckpoint = preload("res://scripts/network/online_checkpoint.gd")
var tunnel = TunnelManager.new()

signal latency_changed
signal players_changed
signal social_changed

const SOCIAL_PRESETS := ["Chào mọi người!", "Chờ mình chút", "Hay lắm!", "Chơi vui nhé!", "Đừng vào ô đó!", "May quá!", "Cảm ơn nha!", "Tới công chuyện!"]
const SOCIAL_EMOTES := ["Vẫy tay", "Vỗ tay", "Cười", "Bất ngờ", "Trêu vui", "Thả tim", "Hú vía", "Cổ vũ"]
const SOCIAL_TEXT_MAX: int = 120
const SOCIAL_HISTORY_MAX: int = 40
const SOCIAL_COOLDOWN_MS: int = 1600
var social_messages: Array[Dictionary] = []
var _social_next_submit_ms: int = 0
var _social_sender_cooldowns: Dictionary = {}
signal status_changed(message: String)
signal connection_changed
signal recovery_changed
signal opening_started
signal opening_revealed(index: int, seat: int)
signal recovery_snapshot_needed
signal checkpoint_restoration_requested(data: Dictionary)
signal match_config_changed
signal network_turn_changed(active_seat: int, turn: int, round_number: int)
signal movement_started(seat: int, d1: int, d2: int, steps: int, collect_go: bool)
signal movement_finished(seat: int, position: int, cash: int, stats: Dictionary, again: bool, purchase: bool, upgrade: bool, rent_blocked: bool, rent_message: String)
signal host_roll_requested(seat: int)
signal host_round_boundary

signal snapshot_received(data: Dictionary)
signal clock_received(data: Dictionary)
signal host_purchase_requested(seat: int, level: int)
signal purchase_retry
signal host_upgrade_requested(seat: int, count: int)
signal upgrade_retry
signal host_sale_requested(seat: int, ids: Array[int])
var pending_debt: Dictionary = {}
var pending_card: Dictionary = {}
var pending_target: Dictionary = {}
signal target_requested(seat: int, choice: int)
signal special_requested(seat: int, choice: int)
var bankrupt_seats: Array[int] = []
var purchase_again: bool = false
var snapshot_revision: int = 0
var _full_revision: int = -1
var _full_state: Dictionary = {}
const MAX_CLOCK_UPDATES := 4
var action_revision: int = 0
var move_phase: int = 0 # 0 roll, 1 moving, 2 end, 3 purchase, 4 upgrade, 5 debt hold
var doubles_count: int = 0
var loaded_peers: Dictionary = {}
var turn_test_ready: bool = false
var test_active_seat: int = 0
const OpeningDraw = preload("res://scripts/ui/opening_draw.gd")
var first_turn_seat: int = 0
var opening_pending: bool = false
var opening_order: Array[int] = []
var test_turn: int = 1
var test_round: int = 1

var match_started: bool = false
var match_seats: Dictionary = {}
var match_names: Array[String] = []
var match_colors: Array[int] = []
const Architecture = preload("res://scripts/pho_hoi/architecture.gd")
var classic_seats: Array[bool] = []
var match_characters: Array[int] = []
var lobby_revision:=0
var match_rules: Dictionary = Rules.BASE.duplicate()
var match_mode: int = 0
var match_minutes: int = 60
var match_starting_money: int = 1500
var lobby_config_locked: bool = false
var main_scene_path: String = ""
var lobby_scene_path: String = ""
var returning: bool = false
var server_address: String = ""

const DEFAULT_PORT: int = 8081
const MAX_PLAYERS: int = 6
const DEFAULT_STARTING_MONEY: int = 1500
const MIN_STARTING_MONEY: int = 100
const MAX_STARTING_MONEY: int = 50000
const TOKEN_COLOR_NAMES: Array[String] = ["Đỏ", "Xanh dương", "Xanh lá", "Vàng", "Tím", "Cam"]
const TOKEN_COLORS: Array[Color] = [
	Color("#EF5350"), Color("#42A5F5"), Color("#66BB6A"),
	Color("#FFCA28"), Color("#AB47BC"), Color("#FF7043")
]

var peer: WebSocketMultiplayerPeer

var players: Dictionary = {}

var local_player_name: String = "Người chơi"

var is_host: bool = false
var is_connected: bool = false
var is_connecting: bool = false

const LATENCY_INTERVAL_MS: int = 3000
const LATENCY_TIMEOUT_MS: int = 9000
var latency_ms: Dictionary = {}
var latency_pending: Dictionary = {}
var latency_last_seen: Dictionary = {}
var latency_next_probe: int = 0
# Coalesce only the cosmetic ping table. Replies still update the watchdog immediately.
const LATENCY_BATCH_MS := 120
var _latency_due := -1
var _last_latency: Dictionary = {}
var _last_targets: PackedInt32Array = PackedInt32Array()

const CONNECTION_TIMEOUT_MS: int = 20000
var connection_started_ms: int = 0
var last_host_probe_ms: int = 0
var peer_watch: Dictionary = {}

var status_message: String = "Chưa kết nối"
var online_retry_available: bool = false
var online_retry_until_ms: int = 0

# A receipt belongs to one live host session and stays only in RAM.
const RECOVERY_WINDOW_MS := 180000
const GRACE_MS := 20000
# A zero deadline on the host marks a reserved seat currently played by AI.
var assistants: Array[int] = []
var waiting_seats: Array[int] = []
var pause_until := 0
var retry_count := 0
var retry_paused := false
var latency_samples := {}
var _published_samples := {}
var network_save_pending := false
var network_save_note := ""
var _last_backup := -60000
signal network_notice(message:String)
var version: String:
	get: return str(ProjectSettings.get_setting("application/config/version",""))
func _prefix() -> String:
	return "ctp/" + version + "/"

const RECONNECT_ATTEMPT_MS: int = 9000
var reconnect_receipt: String = ""
var recovery_waiting: bool = false
var recovering_client: bool = false
var recovery_deadline: int = 0
var reconnect_next_ms: int = 0
var reconnect_attempt_ms: int = 0
var server_receipts: Dictionary = {}
var missing_peers: Dictionary = {}
var pending_claims: Dictionary = {}
var explicit_client_leave: bool = false
var persistent_profile: String = ""
var pending_profiles: Dictionary = {}
var player_profiles: Dictionary = {}
var saved_match: Dictionary = {}
var restore_seats: Dictionary = {}
var restoring_board: bool = false



func _ready() -> void:
	var migration := preload("res://scripts/core/import_v2.gd").run()
	if migration!=OK:
		push_warning("Chưa sao chép xong bản lưu cũ. Mã lỗi %d"%migration)
		get_tree().set_meta("offline_restore_error","Chưa sao chép xong bản lưu cũ. Kiểm tra dung lượng và mở lại game.")
	add_child(tunnel)
	var scene_net := multiplayer as SceneMultiplayer
	# All gameplay, chat and roster changes go through the host. No guest-to-guest relay.
	scene_net.server_relay = false
	scene_net.auth_callback = _authenticate_peer
	scene_net.auth_timeout = 8.0
	scene_net.peer_authenticating.connect(_on_peer_authenticating)
	scene_net.peer_authentication_failed.connect(_on_peer_authentication_failed)
	tunnel.failed.connect(_on_tunnel_failed)
	tunnel.changed.connect(_on_tunnel_changed)
	multiplayer.peer_connected.connect(
		_on_peer_connected
	)

	multiplayer.peer_disconnected.connect(
		_on_peer_disconnected
	)

	multiplayer.connected_to_server.connect(
		_on_connected_to_server
	)

	multiplayer.connection_failed.connect(
		_on_connection_failed
	)

	multiplayer.server_disconnected.connect(
		_on_server_disconnected
	)


func host_online(player_name: String, checkpoint: Dictionary = {}) -> Error:

	if OS.get_name() != "Windows":
		set_status("Tạo phòng Online chỉ hỗ trợ Windows.")
		return ERR_UNAVAILABLE

	if online_retry_seconds() > 0:
		return ERR_BUSY
	if is_host or is_connected or is_connecting:
		return ERR_ALREADY_IN_USE

	var port: int = DEFAULT_PORT
	var cleanup: Error = disconnect_game()
	if cleanup != OK:
		_set_online_failure(tunnel.status)
		return cleanup

	saved_match = checkpoint.duplicate(true)
	lobby_config_locked = not saved_match.is_empty()
	local_player_name = clean_name(player_name)
	if not saved_match.is_empty():
		local_player_name = str(saved_match["roster"][0]["name"])
		restore_seats[1] = 0
		match_rules = Rules.upgrade(saved_match.snapshot.get("rules",Rules.BASE.merged({"events":false},true)))
		match_mode = int(saved_match["snapshot"]["mode"])
		match_minutes = int(saved_match["snapshot"]["time_limit_minutes"])
		match_starting_money = int(saved_match.get("starting_money", DEFAULT_STARTING_MONEY))

	peer = WebSocketMultiplayerPeer.new()

	var error: Error = peer.create_server(
		port,
		"127.0.0.1"
	)

	if error != OK:
		peer = null
		_set_online_failure("Không thể mở cổng nội bộ %d (lỗi %s). Hãy đóng bản game khác rồi thử lại." % [port, error])
		return error

	multiplayer.multiplayer_peer = peer

	is_host = true
	is_connected = true

	players[1] = {
		"name": local_player_name,
		"is_host": true,
		"ready": true,
		"classic": Architecture.online() if saved_match.is_empty() else Architecture.restored(saved_match.roster[0],0),
		"character_id": 0 if saved_match.is_empty() else int(saved_match["roster"][0].get("character_id", 0)),
		"color_index": 0 if saved_match.is_empty() else int(saved_match["roster"][0].get("color_index", 0))
	}

	set_status("Đang chuẩn bị phòng Online…")

	players_changed.emit()
	match_config_changed.emit()
	connection_changed.emit()

	var tunnel_error: Error = tunnel.start(port)
	if tunnel_error != OK:
		var reason: String = tunnel.status
		_set_online_failure(reason)
		return tunnel_error

	print_verbose("[Network] Online server started: ", port)
	return OK


func _on_tunnel_changed() -> void:
	if is_host and match_started and not tunnel.address.is_empty():
		network_notice.emit(tunnel.status)
		if tunnel.degraded: request_safety_save()
	if is_host and not tunnel.address.is_empty() and status_message == "Đang chuẩn bị phòng Online…":
		set_status("Phòng khôi phục đã mở. Mời lại đúng nhóm cũ." if not saved_match.is_empty() else "Phòng Online đã có địa chỉ mời.")


func online_retry_seconds() -> int:
	return ceili(float(maxi(0, online_retry_until_ms - Time.get_ticks_msec())) / 1000.0)


func cancel_online_pending() -> void:
	var was_starting: bool = is_host and tunnel.address.is_empty()
	if disconnect_game() == OK and was_starting:
		set_status("Đã hủy tạo phòng Online.")


func _on_tunnel_failed(reason: String, retry_delay_ms: int = 0) -> void:
	if is_host and match_started:
		request_safety_save()
		network_notice.emit("Cloudflare đã dừng. Hãy lưu rồi mở lại phòng.")
	elif is_host:
		_set_online_failure(reason, retry_delay_ms)


func _set_online_failure(reason: String, retry_delay_ms: int = 0) -> void:
	disconnect_game()
	online_retry_available = true
	if retry_delay_ms > 0:
		online_retry_until_ms = maxi(online_retry_until_ms, Time.get_ticks_msec() + retry_delay_ms)
	set_status(reason)
	connection_changed.emit()


func join_game(
	player_name: String,
	server_url: String
) -> Error:

	if not server_url.begins_with("wss://") or server_url.length() <= 6:
		set_status("Chỉ hỗ trợ địa chỉ phòng Online bắt đầu bằng wss://.")
		return ERR_INVALID_PARAMETER

	disconnect_game()

	local_player_name = clean_name(player_name)

	peer = WebSocketMultiplayerPeer.new()

	server_address = server_url
	var error: Error = peer.create_client(
		server_url
	)

	if error != OK:
		peer = null
		set_status("Không thể kết nối: %s" % error)
		return error

	multiplayer.multiplayer_peer = peer

	is_connecting = true
	connection_started_ms = Time.get_ticks_msec()

	set_status("Đang kết nối đến máy chủ...")

	connection_changed.emit()

	return OK


func disconnect_game() -> Error:
	_social_next_submit_ms = 0
	_social_sender_cooldowns.clear()
	var had_social_messages := not social_messages.is_empty()
	social_messages.clear()
	assistants.clear()
	waiting_seats.clear()
	latency_samples.clear()
	_published_samples.clear()
	network_save_pending=false
	network_save_note=""
	_last_backup=-60000
	retry_count=0
	retry_paused=false
	pause_until=0
	reconnect_receipt = ""
	recovering_client = false
	recovery_waiting = false
	recovery_deadline = 0
	reconnect_next_ms = 0
	reconnect_attempt_ms = 0
	server_receipts.clear()
	missing_peers.clear()
	pending_claims.clear()
	explicit_client_leave = false
	pending_profiles.clear()
	player_profiles.clear()
	saved_match.clear()
	restore_seats.clear()
	restoring_board = false
	online_retry_available = false
	var tunnel_cleanup: Error = tunnel.stop()
	if peer != null:
		peer.close()

	multiplayer.multiplayer_peer = null

	peer = null

	is_host = false
	is_connected = false
	is_connecting = false

	players.clear()
	latency_ms.clear()
	latency_pending.clear()
	latency_last_seen.clear()
	latency_next_probe = 0
	_latency_due = -1
	_last_latency.clear()
	_last_targets.clear()
	peer_watch.clear()
	connection_started_ms = 0
	last_host_probe_ms = 0
	latency_changed.emit()
	match_started = false
	loaded_peers.clear()
	pending_debt.clear()
	pending_card.clear()
	pending_target.clear()
	bankrupt_seats.clear()
	snapshot_revision = 0
	_full_revision = -1
	_full_state.clear()
	purchase_again = false
	action_revision = 0
	move_phase = 0
	doubles_count = 0
	turn_test_ready = false
	test_active_seat = 0
	first_turn_seat = 0
	opening_pending = false
	opening_order.clear()
	test_turn = 1
	test_round = 1
	match_seats.clear()
	match_names.clear()
	match_colors.clear()
	match_characters.clear()
	classic_seats.clear()
	match_rules = Rules.BASE.duplicate()
	match_mode = 0
	match_minutes = 60
	match_starting_money = DEFAULT_STARTING_MONEY
	lobby_config_locked = false

	set_status("Chưa kết nối" if tunnel_cleanup == OK else tunnel.status)

	if had_social_messages:
		social_changed.emit()
	players_changed.emit()
	connection_changed.emit()
	return tunnel_cleanup


func clean_name(value: String) -> String:
	var result: String = value.strip_edges()

	if result.is_empty():
		result = "Người chơi"

	return result.substr(0, 24)


func set_status(message: String) -> void:
	status_message = message

	status_changed.emit(message)


func _on_peer_authenticating(id: int) -> void:
	if not is_host and id == 1:
		var request := (_prefix()+"resume:") + reconnect_receipt
		if not recovering_client:
			if persistent_profile.is_empty():
				persistent_profile = OnlineCheckpoint.get_profile()
			request = (_prefix()+"join:") + persistent_profile
		(multiplayer as SceneMultiplayer).send_auth(id, request.to_utf8_buffer())


func _authenticate_peer(id: int, packet: PackedByteArray) -> void:
	var scene_net := multiplayer as SceneMultiplayer
	if packet.size() > 96:
		scene_net.disconnect_peer.call_deferred(id)
		return
	var request := packet.get_string_from_utf8()
	if not is_host:
		if id!=1: return
		if request==_prefix()+"ok":
			scene_net.complete_auth(id)
			return
		var reason:="Khác phiên bản. Bạn dùng v%s. Hãy kiểm tra phiên bản của chủ phòng."%version
		if request.begins_with("ctp/"):
			var remote:=request.get_slice("/",1)
			if remote!=version and remote.is_valid_filename() and remote.length()<=18 and remote.replace(".","").is_valid_int():
				reason="Khác phiên bản. Bạn dùng v%s, chủ phòng dùng v%s."%[version,remote]
			elif request==_prefix()+"full": reason="Phòng đã đủ người."
			elif request==_prefix()+"seat": reason="Không khớp ghế đã lưu. Hãy dùng đúng máy và hồ sơ đã chơi."
			elif request==_prefix()+"playing": reason="Trận đang diễn ra. Hãy kết nối lại từ cửa sổ game cũ."
		if recovering_client:
			# The host may still be detecting a half-open connection.
			_schedule_reconnect.call_deferred()
		else:
			disconnect_game.call_deferred()
			_report_connection_denied.call_deferred(reason)
		return
	if not request.begins_with(_prefix()):
		# Older clients understand only the legacy refusal.
		_deny_room_join(id,"version" if request.begins_with("ctp/") else "legacy")
		return
	if match_started:
		var previous := -1
		if request.begins_with((_prefix()+"resume:")):
			previous = _find_recovery_claim(request.substr((_prefix()+"resume:").length()))
		if previous < 0:
			_deny_room_join(id,"playing")
			return
		pending_claims[id] = previous
	else:
		var prefix := (_prefix()+"join:")
		var profile := request.substr(prefix.length()) if request.begins_with(prefix) else ""
		if not OnlineCheckpoint.valid_digest(profile) or players.size()+pending_profiles.size() >= MAX_PLAYERS:
			_deny_room_join(id,"full")
			return
		var digest := profile.sha256_text()
		if not saved_match.is_empty() and (_saved_seat(digest) < 1 or player_profiles.values().has(digest) or pending_profiles.values().has(digest)):
			_deny_room_join(id)
			return
		pending_profiles[id] = digest
	if scene_net.send_auth(id, (_prefix()+"ok").to_utf8_buffer()) == OK:
		scene_net.complete_auth(id)
	else:
		pending_claims.erase(id)
		scene_net.disconnect_peer.call_deferred(id)


func _deny_room_join(id: int, reason:String="seat") -> void:
	# Only an auth-stage message; no names, seat list or match state sent.
	(multiplayer as SceneMultiplayer).send_auth(id, ("ctp-v123:denied" if reason=="legacy" else _prefix()+reason).to_utf8_buffer())


func _report_connection_denied(reason: String) -> void:
	set_status(reason)


func _saved_seat(profile_digest: String) -> int:
	var roster: Array = saved_match.get("roster", [])
	for seat in range(1, roster.size()):
		if String(roster[seat].get("profile", "")) == profile_digest:
			return seat
	return -1


func has_saved_online() -> bool:
	return OnlineCheckpoint.has_file()


func host_saved_online(player_name: String) -> Error:
	var loaded := OnlineCheckpoint.load_match()
	if loaded.is_empty():
		set_status("Không tìm thấy bản lưu Online hợp lệ trên máy này.")
		return ERR_FILE_CORRUPT
	return host_online(player_name, loaded)


func save_online_checkpoint(snapshot: Dictionary, chance_deck: Array, fortune_deck: Array, title: String = "", slot_id: String = "", auto: bool = false, picture: PackedByteArray = PackedByteArray()) -> Error:
	if not is_host or not is_connected or not match_started or not turn_test_ready or recovery_blocks_gameplay() or move_phase not in [0, 2] or not pending_debt.is_empty() or not pending_card.is_empty() or not pending_target.is_empty():
		return ERR_BUSY
	var roster: Array[Dictionary] = []
	var hashes: Dictionary = {}
	for seat in range(match_seats.size()):
		var id := seat_peer_id(seat)
		if id < 0 or not players.has(id) or seat >= match_names.size():
			return ERR_INVALID_DATA
		var info := {"name": match_names[seat], "color_index": match_color_index(seat), "character_id": match_character(seat), "classic": match_classic(seat)}
		if seat != 0:
			var digest := str(player_profiles.get(id, ""))
			if digest.is_empty() or hashes.has(digest):
				return ERR_INVALID_DATA
			info["profile"] = digest
			hashes[digest] = true
		roster.append(info)
	return OnlineCheckpoint.save_match({
		"version": OnlineCheckpoint.VERSION,
		"roster": roster,
		"starting_money": match_starting_money,
		"snapshot": snapshot,
		"chance_deck": chance_deck.duplicate(true),
		"fortune_deck": fortune_deck.duplicate(true),
		"purchase_again": purchase_again
	},title,slot_id,auto,picture)


func _find_recovery_claim(receipt: String) -> int:
	if receipt.length()!=64 or not match_started or move_phase==6 or returning:
		return -1
	for old_id in missing_peers:
		if server_receipts.get(old_id, "") == receipt and not pending_claims.values().has(old_id):
			return int(old_id)
	return -1


func _on_peer_authentication_failed(id: int) -> void:
	pending_claims.erase(id)
	pending_profiles.erase(id)


func _on_peer_connected(peer_id: int) -> void:
	if is_host and match_started:
		_accept_recovery.call_deferred(peer_id)


func _accept_recovery(peer_id: int) -> void:
	if not is_host or not match_started or not multiplayer.get_peers().has(peer_id) or not pending_claims.has(peer_id):
		pending_claims.erase(peer_id)
		return
	var old_id := int(pending_claims[peer_id])
	pending_claims.erase(peer_id)
	if not missing_peers.has(old_id) or move_phase==6 or not match_seats.has(old_id):
		(multiplayer as SceneMultiplayer).disconnect_peer(peer_id)
		return
	if peer_id != old_id:
		peer_watch.erase(old_id)
		match_seats[peer_id] = match_seats[old_id]
		match_seats.erase(old_id)
		players[peer_id] = players[old_id]
		players.erase(old_id)
		if _social_sender_cooldowns.has(old_id):
			_social_sender_cooldowns[peer_id] = _social_sender_cooldowns[old_id]
			_social_sender_cooldowns.erase(old_id)
		server_receipts[peer_id] = server_receipts[old_id]
		server_receipts.erase(old_id)
		player_profiles[peer_id] = player_profiles.get(old_id, "")
		player_profiles.erase(old_id)
		loaded_peers.erase(old_id)
	loaded_peers[peer_id] = true
	peer_watch[peer_id] = Time.get_ticks_msec()
	missing_peers.erase(old_id)
	var seat:int=match_seats[peer_id]
	if seat==test_active_seat:
		action_revision+=1
	network_notice.emit("%s đã kết nối lại."%match_names[seat])
	_last_targets.clear()
	_queue_latency()
	receive_recovery_seats.rpc(match_seats)
	sync_players()
	_broadcast_recovery()
	# If a move was already animating, its normal final snapshot will unlock the client.
	recovery_snapshot_needed.emit()
	if not turn_test_ready and not opening_pending:
		_mark_main_loaded(peer_id)


func _set_recovery_waiting(value: bool) -> void:
	if recovery_waiting == value:
		return
	recovery_waiting = value
	recovery_changed.emit()


func request_safety_save() -> void:
	if is_host and match_started and move_phase!=6 and Time.get_ticks_msec()-_last_backup>=30000:
		network_save_pending=true
		network_save_note="Đang chờ thời điểm an toàn để lưu"

func finish_safety_save(success:bool) -> void:
	network_save_pending=false
	network_save_note="Đã tự lưu khi gián đoạn" if success else "Không thể tự lưu. Hãy lưu thủ công."
	if success: _last_backup=Time.get_ticks_msec()
	network_notice.emit(network_save_note)

func _broadcast_recovery() -> void:
	if not is_host or not match_started: return
	var waiting:Array[int]=[]
	var bots:Array[int]=[]
	var until:=0
	for id in missing_peers:
		if not match_seats.has(id): continue
		if missing_peers[id]==0:
			bots.append(match_seats[id])
		else:
			waiting.append(match_seats[id])
			until=maxi(until,missing_peers[id])
	# Other guests can already be closing within the same WebSocket poll.
	var duration:=maxi(0,until-Time.get_ticks_msec())
	if peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		for id in multiplayer.get_peers():
			if not match_seats.has(id) or missing_peers.has(id): continue
			var socket:=peer.get_peer(id)
			if socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
				receive_recovery_pause.rpc_id(id,waiting,bots,duration)
	receive_recovery_pause(waiting,bots,duration)

func assist_now() -> void:
	if not is_host or not match_started or not recovery_waiting or move_phase==6: return
	for id in missing_peers: missing_peers[id]=0
	_broadcast_recovery()

func _tick_seats(now:int) -> void:
	if move_phase==6:
		for id in missing_peers.keys():
			_remove_room_peer(id)
		missing_peers.clear()
		_broadcast_recovery()
		return
	var changed:=false
	for id in missing_peers:
		if int(missing_peers[id])>0 and now>=int(missing_peers[id]):
			missing_peers[id]=0
			changed=true
	if changed: _broadcast_recovery()

func _hold_lost_peer(peer_id: int) -> void:
	if missing_peers.has(peer_id):
		return
	if move_phase == 6 or not server_receipts.has(peer_id):
		_abort_match.call_deferred("Người chơi mất kết nối. Trận đấu đã kết thúc.")
		return
	missing_peers[peer_id] = Time.get_ticks_msec() + GRACE_MS
	request_safety_save()
	latency_samples.erase(peer_id)
	latency_ms.erase(peer_id)
	latency_pending.erase(peer_id)
	latency_last_seen.erase(peer_id)
	_queue_latency()
	_broadcast_recovery()
	if not turn_test_ready and not opening_pending:
		_mark_main_loaded.call_deferred(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	pending_claims.erase(peer_id)
	pending_profiles.erase(peer_id)
	if not is_host:
		return
	peer_watch.erase(peer_id)
	if match_started and match_seats.has(peer_id) and move_phase != 6:
		_hold_lost_peer(peer_id)
		return
	# Keep the finished seat map for the result and journal. Only remove
	# the departing peer from the live lobby roster.
	_remove_room_peer(peer_id)


func _remove_room_peer(peer_id: int) -> void:
	if not players.has(peer_id):
		return
	latency_samples.erase(peer_id)
	latency_ms.erase(peer_id)
	latency_pending.erase(peer_id)
	latency_last_seen.erase(peer_id)
	_queue_latency()
	peer_watch.erase(peer_id)
	players.erase(peer_id)
	_social_sender_cooldowns.erase(peer_id)
	server_receipts.erase(peer_id)
	player_profiles.erase(peer_id)
	restore_seats.erase(peer_id)
	# Wait until the poll has drained simultaneous WebSocket close events.
	if not _roster_queued:
		_roster_queued = true
		_flush_roster.call_deferred()


var _roster_queued := false

func _flush_roster() -> void:
	_roster_queued = false
	if is_host and is_connected and not returning and peer != null:
		sync_players()


@rpc("authority", "call_remote", "reliable")
func receive_reconnect_receipt(receipt: String) -> void:
	if not is_host and receipt.length() == 64:
		reconnect_receipt = receipt


@rpc("authority", "call_remote", "reliable")
func receive_recovery_seats(seats: Dictionary) -> void:
	if match_started and not is_host:
		match_seats = seats.duplicate(true)


@rpc("authority", "call_local", "reliable")
func receive_recovery_pause(waiting:Array[int], bots:Array[int], duration:int) -> void:
	if not match_started: return
	for seat in bots:
		if not assistants.has(seat): network_notice.emit("AI đang chơi thay %s."%match_names[seat])
	for seat in assistants:
		if not is_host and not bots.has(seat) and move_phase!=6: network_notice.emit("%s đã trở lại."%match_names[seat])
	waiting_seats.assign(waiting)
	assistants.assign(bots)
	pause_until=Time.get_ticks_msec()+duration
	_set_recovery_waiting(not waiting.is_empty())
	latency_changed.emit()

func recovery_blocks_gameplay() -> bool:
	return match_started and (recovery_waiting or recovering_client or explicit_client_leave or restoring_board)


func _on_connected_to_server() -> void:
	is_connected = true
	is_connecting = false
	last_host_probe_ms = Time.get_ticks_msec()
	if recovering_client:
		reconnect_attempt_ms = Time.get_ticks_msec() + RECONNECT_ATTEMPT_MS
		return
	set_status("Đã kết nối đến máy chủ")
	connection_changed.emit()
	register_player.rpc_id(1, local_player_name, Architecture.online())


func _drop_client_transport() -> void:
	is_connected = false
	is_connecting = false
	if peer != null:
		peer.close()
	multiplayer.multiplayer_peer = null
	peer = null


func _schedule_reconnect() -> void:
	if not recovering_client or returning: return
	_drop_client_transport()
	reconnect_attempt_ms = 0
	reconnect_next_ms = Time.get_ticks_msec() + [700,1500,2500,4000,6000][mini(4,retry_count)]

func retry_now() -> void:
	if not recovering_client or returning or peer!=null: return
	if retry_paused:
		retry_count=0
		retry_paused=false
		recovery_deadline=Time.get_ticks_msec()+RECOVERY_WINDOW_MS
	reconnect_next_ms=0


func _begin_client_recovery() -> void:
	if not match_started or returning: return
	if explicit_client_leave:
		_abort_match.call_deferred("Đã rời trận đấu.")
		return
	if recovering_client:
		_schedule_reconnect()
		return
	if move_phase == 6 or reconnect_receipt.is_empty() or server_address.is_empty():
		_abort_match.call_deferred("Máy chủ đã ngắt kết nối. Trận đấu đã kết thúc.")
		return
	recovering_client = true
	retry_count=0
	retry_paused=false
	recovery_deadline = Time.get_ticks_msec() + RECOVERY_WINDOW_MS
	recovery_changed.emit()
	_schedule_reconnect()


func _pump_reconnect(now: int) -> void:
	if retry_paused: return
	if now >= recovery_deadline:
		retry_paused=true
		_drop_client_transport()
		return
	if (is_connecting or is_connected) and now >= reconnect_attempt_ms:
		_schedule_reconnect()
	if peer != null or now < reconnect_next_ms:
		return
	retry_count+=1
	peer = WebSocketMultiplayerPeer.new()
	if peer.create_client(server_address) != OK:
		_schedule_reconnect()
		return
	is_connecting = true
	reconnect_attempt_ms = now + RECONNECT_ATTEMPT_MS
	multiplayer.multiplayer_peer = peer


func _on_connection_failed() -> void:
	if recovering_client:
		_schedule_reconnect()
		return
	disconnect_game()
	set_status("Kết nối thất bại")


func _on_server_disconnected() -> void:
	if match_started:
		_begin_client_recovery.call_deferred()
		return
	disconnect_game()
	set_status("Máy chủ đã ngắt kết nối")


@rpc("any_peer", "call_remote", "reliable")
func register_player(player_name: String, classic: bool = false) -> void:
	if not multiplayer.is_server():
		return

	var sender_id: int = \
		multiplayer.get_remote_sender_id()

	if sender_id == 1:
		return

	if players.has(sender_id):
		return

	if match_started or players.size() >= MAX_PLAYERS or not pending_profiles.has(sender_id):
		(multiplayer as SceneMultiplayer).disconnect_peer(sender_id)
		return
	var color_index := first_free_color()
	var character := first_free_character()
	var digest := str(pending_profiles[sender_id])
	pending_profiles.erase(sender_id)
	if not saved_match.is_empty():
		var seat := _saved_seat(digest)
		if seat < 1 or restore_seats.values().has(seat):
			(multiplayer as SceneMultiplayer).disconnect_peer(sender_id)
			return
		restore_seats[sender_id] = seat
		player_name = str(saved_match["roster"][seat]["name"])
		character = int(saved_match["roster"][seat].get("character_id", seat))
		classic = Architecture.restored(saved_match.roster[seat],seat)
		color_index = int(saved_match["roster"][seat].get("color_index", seat))
	if color_index < 0:
		(multiplayer as SceneMultiplayer).disconnect_peer(sender_id)
		return
	player_profiles[sender_id] = digest

	var receipt := Crypto.new().generate_random_bytes(32).hex_encode()
	if receipt.length() != 64:
		(multiplayer as SceneMultiplayer).disconnect_peer(sender_id)
		return
	server_receipts[sender_id] = receipt
	receive_reconnect_receipt.rpc_id(sender_id, receipt)

	players[sender_id] = {
		"name": clean_name(player_name),
		"is_host": false,
		"ready": false,
		"character_id": character,
		"classic": classic,
		"color_index": color_index
	}

	print_verbose(
		"[Network] Player registered: ",
		sender_id
	)

	sync_players()
	receive_config.rpc_id(sender_id, match_mode, match_minutes, match_starting_money, lobby_config_locked,match_rules)


func sync_players() -> void:
	if not is_host:
		return

	if match_mode==Rules.Mode.TEAMS and not match_started:
		var order:=build_seat_map() if saved_match.is_empty() else restore_seats
		var changed:=false
		for id in players:
			var seat:int=order.get(id,0)
			if players[id].get("team_seat",-1)!=seat: changed=true
			players[id]["team_seat"]=seat
		if changed and saved_match.is_empty():
			lobby_revision+=1
			for id in players:
				if id!=1: players[id].ready=false
	if players.has(1):
		players[1]["rules_revision"]=lobby_revision
		if not match_started and not saved_match.is_empty():
			var names:Array[String]=[]
			for item in saved_match.roster: names.append(str(item.name))
			players[1]["restore_names"]=names
			for id in players: players[id]["saved_seat"]=restore_seats.get(id,-1)
		elif not match_started:
			players[1].erase("restore_names")
			for id in players: players[id].erase("saved_seat")
	receive_players.rpc(players)


@rpc("authority", "call_local", "reliable")
func receive_players(
	new_players: Dictionary
) -> void:

	players = new_players.duplicate(true)

	players_changed.emit()


# Social lines are room-scoped and intentionally excluded from all snapshots and saves.
func social_wait_ms() -> int:
	return maxi(0,_social_next_submit_ms-Time.get_ticks_msec())

func submit_social(kind: int, payload: String) -> bool:
	var now := Time.get_ticks_msec()
	if _social_next_submit_ms > now or not local_registered() or peer == null:
		return false
	if returning or recovering_client or explicit_client_leave:
		return false
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	if _social_resolve_text(kind, payload).is_empty():
		return false
	if is_host:
		if not _accept_social(1, kind, payload):
			return false
	elif rpc_id(1, "request_social", kind, payload) != OK:
		return false
	_social_next_submit_ms = now + SOCIAL_COOLDOWN_MS
	return true


@rpc("any_peer", "call_remote", "reliable")
func request_social(kind: int, payload: String) -> void:
	_accept_social(multiplayer.get_remote_sender_id(), kind, payload)


func _accept_social(sender: int, kind: int, payload: String) -> bool:
	if not is_host or not is_connected or not multiplayer.is_server() or returning or peer == null:
		return false
	var connected_peers := multiplayer.get_peers()
	if not players.has(sender) or (sender != 1 and not connected_peers.has(sender)):
		return false
	if missing_peers.has(sender) or (match_started and not match_seats.has(sender)):
		return false
	var now := Time.get_ticks_msec()
	if int(_social_sender_cooldowns.get(sender, 0)) > now:
		return false
	var message := _social_resolve_text(kind, payload)
	if message.is_empty():
		return false
	_social_sender_cooldowns[sender] = now + SOCIAL_COOLDOWN_MS
	var player_name := _social_safe_name(str(players[sender].get("name", "")))
	for id in connected_peers:
		if players.has(id) and not missing_peers.has(id) and (not match_started or match_seats.has(id)):
			receive_social.rpc_id(id, sender, player_name, kind, message)
	_append_social(sender, player_name, kind, message)
	return true


@rpc("authority", "call_remote", "reliable")
func receive_social(sender: int, player_name: String, kind: int, message: String) -> void:
	if is_host or not local_registered() or returning or explicit_client_leave:
		return
	if not players.has(sender):
		return
	# Do not accept a different wire label for a preset or emote.
	if kind == 0 and _social_resolve_text(kind, message) != message:
		return
	if kind == 1 and not SOCIAL_PRESETS.has(message):
		return
	if kind == 2 and not SOCIAL_EMOTES.has(message):
		return
	if kind < 0 or kind > 2 or message.is_empty():
		return
	_append_social(sender, _social_safe_name(player_name), kind, message)


func _append_social(sender: int, player_name: String, kind: int, message: String) -> void:
	if social_messages.size() >= SOCIAL_HISTORY_MAX:
		social_messages.pop_front()
	social_messages.append({"peer_id": sender, "name": player_name, "kind": kind, "text": message})
	social_changed.emit()


func _social_resolve_text(kind: int, payload: String) -> String:
	if kind == 1 or kind == 2:
		if payload.length() != 1:
			return ""
		var index := payload.unicode_at(0) - 0x30
		var choices := SOCIAL_PRESETS if kind == 1 else SOCIAL_EMOTES
		return str(choices[index]) if index >= 0 and index < choices.size() else ""
	if kind != 0 or payload.is_empty() or payload.length() > SOCIAL_TEXT_MAX:
		return ""
	for i in range(payload.length()):
		if not _social_is_printable(payload.unicode_at(i)):
			return ""
	return payload.strip_edges()


func _social_safe_name(value: String) -> String:
	var safe := ""
	for i in range(mini(value.length(), 24)):
		if _social_is_printable(value.unicode_at(i)):
			safe += value.substr(i, 1)
	return clean_name(safe)


func _social_is_printable(codepoint: int) -> bool:
	# Exclude controls, line separators and bidi overrides from one-line display.
	return not (codepoint < 0x20 or (codepoint >= 0x7f and codepoint <= 0x9f)
		or codepoint == 0xad or codepoint == 0x061c or codepoint == 0x180e
		or (codepoint >= 0x200b and codepoint <= 0x200f and codepoint != 0x200d)
		or (codepoint >= 0x2028 and codepoint <= 0x202e)
		or (codepoint >= 0x2060 and codepoint <= 0x206f) or codepoint == 0xfeff
		or (codepoint >= 0xfff9 and codepoint <= 0xfffb))


func get_player_count() -> int:
	return players.size()

# Day 15: lobby-only authority probe. No gameplay mutation.
func build_seat_map() -> Dictionary:
	var result: Dictionary = {}
	var ids: Array = players.keys()
	ids.sort()
	for i in range(ids.size()):
		result[int(ids[i])] = i
	return result


func can_act(sender_id: int, active_player_id: int, seats: Dictionary) -> bool:
	return is_host and is_connected and not returning and not recovery_waiting and players.has(sender_id) and seats.has(sender_id) and int(seats[sender_id]) == active_player_id


func request_authority_test() -> void:
	if not is_connected:
		return
	if is_host:
		_run_authority_test(1)
	else:
		probe_authority.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func probe_authority() -> void:
	if not is_host or not multiplayer.is_server():
		return
	_run_authority_test(multiplayer.get_remote_sender_id())


func _run_authority_test(sender_id: int) -> void:
	if not is_host or not players.has(sender_id):
		return
	var seats: Dictionary = build_seat_map()
	# Simulated active seat is 0, not an actual match.
	var allowed: bool = can_act(sender_id, 0, seats)
	var message: String = "[Authority] Peer %d | Seat %d | %s" % [sender_id, int(seats[sender_id]), "ACCEPT" if allowed else "DENY"]
	print_verbose(message)
	if sender_id == 1:
		set_status(message)
	else:
		receive_authority_test.rpc_id(sender_id, message)


@rpc("authority", "call_remote", "reliable")
func receive_authority_test(message: String) -> void:
	set_status(message)
	print_verbose(message)


func local_registered() -> bool:
	return is_connected and multiplayer.has_multiplayer_peer() and players.has(multiplayer.get_unique_id())

func toggle_ready() -> void:
	if not local_registered() or is_host or match_started:
		return
	var data: Dictionary = players[multiplayer.get_unique_id()]
	request_player_ready.rpc_id(1, not bool(data.get("ready", false)), int(players.get(1,{}).get("rules_revision",0)))

@rpc("any_peer", "call_remote", "reliable")
func request_player_ready(value: bool, revision:int) -> void:
	if value and revision!=lobby_revision: return
	if not is_host or not multiplayer.is_server() or match_started:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 1 or not players.has(sender):
		return
	players[sender]["ready"] = value
	sync_players()

func match_classic(seat: int) -> bool:
	return seat >= 0 and seat < classic_seats.size() and classic_seats[seat]

func select_estate(classic: bool) -> void:
	if not local_registered() or match_started or lobby_config_locked: return
	if is_host: _apply_estate(1,classic)
	else: request_estate.rpc_id(1,classic)

@rpc("any_peer", "call_remote", "reliable")
func request_estate(classic: bool) -> void:
	if is_host and multiplayer.is_server():
		_apply_estate(multiplayer.get_remote_sender_id(),classic)

func _apply_estate(sender: int, classic: bool) -> void:
	if not is_host or match_started or not players.has(sender) or not saved_match.is_empty() or lobby_config_locked: return
	if players[sender].get("classic",false) == classic: return
	players[sender]["classic"] = classic
	if sender != 1: players[sender]["ready"] = false
	sync_players()

func match_character(seat: int) -> int:
	return match_characters[seat] if seat >= 0 and seat < match_characters.size() else clampi(seat, 0, Characters.NAMES.size() - 1)

func character_taken(index: int, except_peer: int = -1) -> bool:
	for id in players:
		if int(id) != except_peer and int(players[id].get("character_id", -1)) == index:
			return true
	return false

func first_free_character() -> int:
	for index in Characters.NAMES.size():
		if not character_taken(index):
			return index
	return -1

func select_character(index: int) -> void:
	if not local_registered() or match_started or lobby_config_locked:
		return
	if is_host:
		_apply_character(1, index)
	else:
		request_character.rpc_id(1, index)

@rpc("any_peer", "call_remote", "reliable")
func request_character(index: int) -> void:
	if is_host and multiplayer.is_server():
		_apply_character(multiplayer.get_remote_sender_id(), index)

func _apply_character(sender: int, index: int) -> void:
	if not is_host or match_started or not players.has(sender) or not saved_match.is_empty() or lobby_config_locked:
		return
	if index < 0 or index >= Characters.NAMES.size() or character_taken(index, sender):
		if sender != 1:
			receive_players.rpc_id(sender, players)
		return
	if players[sender].get("character_id") == index:
		return
	players[sender]["character_id"] = index
	if sender != 1:
		players[sender]["ready"] = false
	sync_players()

func match_color_index(seat: int) -> int:
	return match_colors[seat] if seat >= 0 and seat < match_colors.size() else clampi(seat, 0, TOKEN_COLORS.size() - 1)


func color_is_taken(index: int, except_peer: int = -1) -> bool:
	for id in players:
		if int(id) != except_peer and int(players[id].get("color_index", -1)) == index:
			return true
	return false


func first_free_color() -> int:
	for index in range(TOKEN_COLORS.size()):
		if not color_is_taken(index):
			return index
	return -1


func select_token_color(index: int) -> void:
	if not local_registered() or match_started:
		return
	if is_host:
		_apply_token_color(1, index)
	else:
		request_token_color.rpc_id(1, index)


@rpc("any_peer", "call_remote", "reliable")
func request_token_color(index: int) -> void:
	if is_host and multiplayer.is_server():
		_apply_token_color(multiplayer.get_remote_sender_id(), index)


func _apply_token_color(sender: int, index: int) -> void:
	if not is_host or match_started or not players.has(sender):
		return
	if not saved_match.is_empty() or index < 0 or index >= TOKEN_COLORS.size() or color_is_taken(index, sender):
		# Restore each selector to the authoritative roster if two players race for a color.
		sync_players()
		return
	if int(players[sender].get("color_index", -1)) == index:
		return
	players[sender]["color_index"] = index
	if sender != 1:
		players[sender]["ready"] = false
	sync_players()


func set_match_config(mode: int, minutes: int, starting_money: int = DEFAULT_STARTING_MONEY, rules: Dictionary = {}) -> void:
	if not is_host or match_started or not is_connected or not saved_match.is_empty() or lobby_config_locked:
		return
	var next := match_rules if rules.is_empty() else rules
	if not Rules.valid(next) or mode<0 or mode>=Rules.NAMES.size() or minutes < 1 or minutes > 180 or starting_money < MIN_STARTING_MONEY or starting_money > MAX_STARTING_MONEY:
		return
	if next==match_rules and mode == match_mode and minutes == match_minutes and starting_money == match_starting_money:
		return
	for id in players:
		if int(id) != 1:
			players[id]["ready"] = false
	lobby_revision+=1
	receive_config.rpc(mode, minutes, starting_money, false,next)
	sync_players()

@rpc("authority", "call_local", "reliable")
func receive_config(mode: int, minutes: int, starting_money: int = DEFAULT_STARTING_MONEY, locked: bool = false, rules: Dictionary = Rules.BASE) -> void:
	if not Rules.valid(rules) or mode<0 or mode>=Rules.NAMES.size(): return
	match_rules = Rules.upgrade(rules)
	match_mode = mode
	match_minutes = minutes
	match_starting_money = clampi(starting_money, MIN_STARTING_MONEY, MAX_STARTING_MONEY)
	lobby_config_locked = locked
	match_config_changed.emit()

func can_start_match() -> bool:
	if not is_host or not is_connected or match_started or players.size() < 2 or tunnel.degraded:
		return false
	if not Rules.error(match_mode,match_starting_money,players.size(),match_rules).is_empty(): return false
	if not saved_match.is_empty() and restore_seats.size() != saved_match["roster"].size():
		return false
	for id in players:
		if int(id) != 1 and not bool(players[id].get("ready", false)):
			return false
	return true

func request_start_match() -> void:
	if not can_start_match():
		return
	if main_scene_path.is_empty() or main_scene_path == lobby_scene_path or not ResourceLoader.exists(main_scene_path, "PackedScene"):
		set_status("Hãy cấu hình Game Scene trong Inspector của Lobby")
		return
	var restoring := not saved_match.is_empty()
	var seats := restore_seats.duplicate(true) if restoring else build_seat_map()
	var revision_base := maxi(action_revision + 1, int(saved_match.get("snapshot", {}).get("action_revision", 0)) + 1)
	begin_match.rpc(seats, players, match_mode, match_minutes, revision_base, restoring, match_starting_money, Rules.resolve_map(match_rules))

@rpc("authority", "call_local", "reliable")
func begin_match(seats: Dictionary, roster: Dictionary, mode: int, minutes: int, revision_base: int, from_save: bool = false, starting_money: int = DEFAULT_STARTING_MONEY, rules: Dictionary = Rules.BASE) -> void:
	if rules.get("city",0)==5 or not Rules.error(mode,starting_money,seats.size(),rules).is_empty(): return
	match_rules=Rules.upgrade(rules)
	if match_started or not is_connected:
		return
	_reset_match_runtime(revision_base)
	restoring_board = from_save
	match_started = true
	match_seats = seats.duplicate(true)
	match_names.clear()
	match_names.resize(seats.size())
	match_colors.clear()
	match_characters.clear()
	classic_seats.clear()
	classic_seats.resize(seats.size())
	match_colors.resize(seats.size())
	match_colors.fill(-1)
	var requested: Array = []
	requested.resize(seats.size())
	var occupied: Array[int] = []
	for id in seats:
		var seat := int(seats[id])
		match_names[seat] = str(roster[id]["name"])
		classic_seats[seat] = bool(roster[id].get("classic",false))
		requested[seat] = roster[id].get("character_id", seat)
		var index := int(roster[id].get("color_index", -1))
		if index >= 0 and index < TOKEN_COLORS.size() and not occupied.has(index):
			match_colors[seat] = index
			occupied.append(index)
	match_characters = Characters.assign_seats(requested, seats.size())
	# Compatibility fallback for roster data without color choices.
	for seat in range(match_colors.size()):
		if match_colors[seat] >= 0:
			continue
		for index in range(TOKEN_COLORS.size()):
			if not occupied.has(index):
				match_colors[seat] = index
				occupied.append(index)
				break
	match_mode = mode
	match_minutes = minutes
	match_starting_money = clampi(starting_money, MIN_STARTING_MONEY, MAX_STARTING_MONEY)
	_enter_match.call_deferred()

func _enter_match() -> void:
	if not match_started:
		return
	var error: Error = get_tree().change_scene_to_file(main_scene_path)
	if error != OK:
		push_error("Cannot load Main: " + str(error))
		_abort_match()

func _abort_match(reason: String = "Trận đấu đã kết thúc do rời phòng.") -> void:
	if returning or not match_started:
		return
	returning = true
	if is_host and not multiplayer.get_peers().is_empty():
		receive_match_closed.rpc(reason)
		await get_tree().create_timer(0.20).timeout
	disconnect_game()
	set_status(reason)
	var error: Error = get_tree().change_scene_to_file(lobby_scene_path)
	if error != OK:
		push_error("Cannot return to Lobby: " + str(error))
	returning = false


@rpc("authority", "call_remote", "reliable")
func receive_match_closed(reason: String) -> void:
	if not is_host and match_started:
		_abort_match.call_deferred(reason)


func leave_match() -> void:
	if not is_host and is_connected and not recovering_client:
		explicit_client_leave = true
		request_permanent_leave.rpc_id(1)
		await get_tree().create_timer(0.35).timeout
	_abort_match.call_deferred()


@rpc("any_peer", "call_remote", "reliable")
func request_permanent_leave() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if is_host and match_started and match_seats.has(sender):
		if move_phase == 6:
			_remove_room_peer(sender)
		else:
			_abort_match.call_deferred("Người chơi đã rời trận đấu.")


# Day 17.1: scene barrier and turn-only test, no dice or economy.
func notify_main_loaded() -> void:
	if not match_started or not is_connected:
		return
	if is_host:
		_mark_main_loaded(1)
	else:
		report_main_loaded.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func report_main_loaded() -> void:
	if is_host and multiplayer.is_server():
		_mark_main_loaded(multiplayer.get_remote_sender_id())

func _mark_main_loaded(sender: int) -> void:
	if not match_started or turn_test_ready or opening_pending or not match_seats.has(sender) or not players.has(sender):
		return
	loaded_peers[sender] = true
	print_verbose("[SceneReady] ", loaded_peers.size(), "/", match_seats.size())
	if loaded_peers.size() == match_seats.size():
		if restoring_board and not saved_match.is_empty():
			prepare_saved_snapshot.rpc()
			checkpoint_restoration_requested.emit(saved_match.duplicate(true))
			saved_match.clear()
			restore_seats.clear()
		else:
			opening_order = OpeningDraw.shuffled_seats(match_seats.size())
			begin_opening_draw.rpc()
			var revision := action_revision
			await get_tree().create_timer(6.0).timeout
			if revision == action_revision and is_host and opening_pending and not opening_order.is_empty():
				choose_opening_card(0)

@rpc("authority", "call_local", "reliable")
func begin_opening_draw() -> void:
	if not match_started or not is_connected or turn_test_ready:
		return
	opening_pending = true
	opening_started.emit()

func choose_opening_card(index: int) -> void:
	if not is_host or not match_started or not opening_pending or index < 0 or index >= opening_order.size():
		return
	var seat := opening_order[index]
	opening_order.clear()
	reveal_opening_card.rpc(index, seat)
	var revision := action_revision
	await get_tree().create_timer(1.15).timeout
	if is_host and match_started and opening_pending and revision == action_revision:
		receive_test_turn.rpc(seat, 1, 1)

@rpc("authority", "call_local", "reliable")
func reveal_opening_card(index: int, seat: int) -> void:
	if opening_pending and seat >= 0 and seat < match_seats.size():
		opening_revealed.emit(index, seat)

@rpc("authority", "call_local", "reliable")
func prepare_saved_snapshot() -> void:
	if match_started and restoring_board:
		turn_test_ready = true
		if is_host:
			restoring_board = false

@rpc("authority", "call_local", "reliable")
func receive_test_turn(active_seat: int, turn: int, round_number: int) -> void:
	if not match_started or not is_connected:
		return
	turn_test_ready = true
	opening_pending = false
	if turn == 1 and round_number == 1:
		first_turn_seat = active_seat
	move_phase = 0
	doubles_count = 0
	action_revision += 1
	test_active_seat = active_seat
	test_turn = turn
	test_round = round_number
	print_verbose("[NetworkTurn] Seat ", active_seat, " | Turn ", turn, " | Round ", round_number)
	network_turn_changed.emit(active_seat, turn, round_number)


func local_can_move_action(phase: int) -> bool:
	return match_started and is_connected and turn_test_ready and not recovery_blocks_gameplay() and not bankrupt_seats.has(test_active_seat) and move_phase == phase and int(match_seats.get(multiplayer.get_unique_id(), -1)) == test_active_seat

func submit_move_action(phase: int) -> void:
	if not local_can_move_action(phase):
		return
	if is_host:
		_handle_move_action(1, phase, action_revision)
	else:
		request_move_action.rpc_id(1, phase, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_move_action(phase: int, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_move_action(multiplayer.get_remote_sender_id(), phase, revision)

func _handle_move_action(sender: int, phase: int, revision: int) -> void:
	if not match_started or not turn_test_ready or revision != action_revision or phase != move_phase or phase not in [0, 2] or bankrupt_seats.has(test_active_seat) or not can_act(sender, test_active_seat, match_seats):
		print_verbose("[Move] DENY peer ", sender)
		return
	if phase == 0:
		move_phase = 1
		host_roll_requested.emit(test_active_seat)
	else:
		advance_solvent_turn()

@rpc("authority", "call_local", "reliable")
func receive_movement(seat: int, d1: int, d2: int, steps: int, collect_go: bool = true) -> void:
	if not match_started or not turn_test_ready:
		return
	move_phase = 1
	action_revision += 1
	movement_started.emit(seat, d1, d2, steps, collect_go)

@rpc("authority", "call_local", "reliable")
func receive_movement_end(seat: int, position: int, cash: int, stats: Dictionary, again: bool, purchase: bool, upgrade: bool, rent_blocked: bool, rent_message: String, special: bool = false) -> void:
	if not match_started or not turn_test_ready:
		return
	purchase_again = again
	move_phase = 8 if special else 5 if rent_blocked else (3 if purchase else (4 if upgrade else (0 if again else 2)))
	action_revision += 1
	movement_finished.emit(seat, position, cash, stats, again, purchase, upgrade, rent_blocked, rent_message)


func publish_snapshot(data: Dictionary, periodic: bool = false) -> void:
	if not is_host or not match_started or not turn_test_ready or move_phase == 1:
		return
	# Same ordered, reliable RPC for full updates and clock-only messages.
	# Capture makes independent copies of the game state. Never omit an event,
	# a recovery, or a change to anything except the three running timers.
	var stable := data.duplicate()
	for key in ["elapsed_seconds", "auto_action_ms", "auto_end_ms"]:
		stable.erase(key)
	snapshot_revision += 1
	if periodic and _full_revision >= 0 and snapshot_revision - _full_revision <= MAX_CLOCK_UPDATES \
			and not recovery_blocks_gameplay() and move_phase != 6 \
			and not data.has("payment_fx") and not data.has("site_fx") and stable == _full_state:
		receive_snapshot.rpc({
			"schema_version": 2, "revision": snapshot_revision, "clock_base": _full_revision,
			"action_revision": action_revision, "move_phase": move_phase,
			"elapsed_seconds": data["elapsed_seconds"], "auto_action_ms": data["auto_action_ms"],
			"auto_end_ms": data["auto_end_ms"]
		})
		return
	_full_state = stable if move_phase != 6 else {}
	_full_revision = snapshot_revision
	data["revision"] = snapshot_revision
	receive_snapshot.rpc(data)

@rpc("authority", "call_remote", "reliable")
func receive_snapshot(data: Dictionary) -> void:
	if is_host or not match_started or (not turn_test_ready and not recovering_client) or (move_phase == 1 and not recovering_client):
		return
	if int(data.get("schema_version", 0)) != 2 or int(data.get("revision", 0)) <= snapshot_revision:
		return
	if recovering_client and not match_seats.has(multiplayer.get_unique_id()):
		return
	if data.has("clock_base"):
		if recovering_client or restoring_board or _full_revision < 0 or int(data["clock_base"]) != _full_revision:
			return
		if int(data["action_revision"]) != action_revision or int(data["move_phase"]) != move_phase:
			return
		snapshot_revision = int(data["revision"])
		clock_received.emit(data)
		return
	snapshot_revision = int(data["revision"])
	_full_revision = snapshot_revision
	turn_test_ready = true
	opening_pending = false
	var restored := recovering_client
	var loaded_checkpoint := restoring_board
	restoring_board = false
	if restored:
		data["restored_connection"] = true
		recovering_client = false
		recovery_deadline = 0
		reconnect_attempt_ms = 0
		last_host_probe_ms = Time.get_ticks_msec()
	snapshot_received.emit(data)
	if restored or loaded_checkpoint:
		recovery_changed.emit()


func submit_purchase(level: int) -> void:
	if not local_can_move_action(3):
		return
	if is_host:
		_handle_purchase(1, level, action_revision)
	else:
		request_purchase.rpc_id(1, level, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_purchase(level: int, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_purchase(multiplayer.get_remote_sender_id(), level, revision)

func _handle_purchase(sender: int, level: int, revision: int) -> void:
	if not match_started or not turn_test_ready or move_phase != 3 or revision != action_revision or not can_act(sender, test_active_seat, match_seats):
		print_verbose("[Purchase] DENY peer ", sender)
		return
	host_purchase_requested.emit(test_active_seat, level)

func reject_purchase() -> void:
	if not is_host or move_phase != 3:
		return
	for id in match_seats:
		if int(match_seats[id]) == test_active_seat:
			if int(id) == 1:
				purchase_retry.emit()
			else:
				retry_purchase.rpc_id(int(id))
			return

@rpc("authority", "call_remote", "reliable")
func retry_purchase() -> void:
	if local_can_move_action(3):
		purchase_retry.emit()

func finish_purchase() -> void:
	if not is_host or move_phase != 3:
		return
	move_phase = 0 if purchase_again else 2
	action_revision += 1


func submit_upgrade(count: int) -> void:
	if not local_can_move_action(4):
		return
	if is_host:
		_handle_upgrade(1, count, action_revision)
	else:
		request_upgrade.rpc_id(1, count, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_upgrade(count: int, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_upgrade(multiplayer.get_remote_sender_id(), count, revision)

func _handle_upgrade(sender: int, count: int, revision: int) -> void:
	if not is_host or not match_started or not turn_test_ready or move_phase != 4 or count < 0 or count > 2 or revision != action_revision or not can_act(sender, test_active_seat, match_seats):
		print_verbose("[Upgrade] DENY peer ", sender)
		return
	host_upgrade_requested.emit(test_active_seat, count)

func reject_upgrade() -> void:
	if not is_host or move_phase != 4:
		return
	for id in match_seats:
		if int(match_seats[id]) == test_active_seat:
			if int(id) == 1:
				upgrade_retry.emit()
			else:
				retry_upgrade.rpc_id(int(id))
			return

@rpc("authority", "call_remote", "reliable")
func retry_upgrade() -> void:
	if local_can_move_action(4):
		upgrade_retry.emit()

func finish_upgrade() -> void:
	if not is_host or move_phase != 4:
		return
	move_phase = 0 if purchase_again else 2
	action_revision += 1


func advance_solvent_turn() -> void:
	if not is_host or not match_started or move_phase != 2:
		return
	var next: int = test_active_seat
	var next_round: int = test_round
	for i in range(match_seats.size()):
		next = (next + 1) % match_seats.size()
		if next == first_turn_seat:
			host_round_boundary.emit()
			if move_phase == 6:
				return
			next_round += 1
		if not bankrupt_seats.has(next):
			receive_test_turn.rpc(next, test_turn + 1, next_round)
			return

func submit_sale(ids: Array[int]) -> void:
	if not local_can_move_action(5):
		return
	if is_host:
		_handle_sale(1, ids, action_revision)
	else:
		request_sale.rpc_id(1, ids, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_sale(ids: Array, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_sale(multiplayer.get_remote_sender_id(), ids, revision)

func _handle_sale(sender: int, ids: Array, revision: int) -> void:
	if not is_host or not match_started or not turn_test_ready or move_phase != 5 or revision != action_revision or not can_act(sender, test_active_seat, match_seats):
		print_verbose("[Debt] DENY peer ", sender)
		return
	var clean: Array[int] = []
	if ids.size() <= 40:
		for id in ids:
			if typeof(id) != TYPE_INT or id < 0 or id >= 40 or clean.has(id):
				clean.clear()
				break
			clean.append(id)
	# Consume revision even on invalid selection so the UI can retry safely.
	action_revision += 1
	host_sale_requested.emit(test_active_seat, clean)


func submit_special(choice: int) -> void:
	if not local_can_move_action(7 if choice >= 2 else 0):
		return
	if is_host:
		_handle_special(1, choice, action_revision)
	else:
		request_special.rpc_id(1, choice, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_special(choice: int, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_special(multiplayer.get_remote_sender_id(), choice, revision)

func _handle_special(sender: int, choice: int, revision: int) -> void:
	if not is_host or not match_started or not turn_test_ready or choice<0 or revision != action_revision or move_phase != (7 if choice >= 2 else 0) or not can_act(sender, test_active_seat, match_seats) or bankrupt_seats.has(test_active_seat):
		print_verbose("[Special] DENY peer ", sender)
		return
	if choice>=2:
		var action:=str(pending_card.get("card",{}).get("action",""))
		if pending_card.is_empty() or choice-2>=preload("res://scripts/cards/market_cards.gd").count_for(action): return
	special_requested.emit(test_active_seat, choice)

func submit_target(choice: int) -> void:
	if not local_can_move_action(9):
		return
	if is_host:
		_handle_target(1, choice, action_revision)
	else:
		request_target.rpc_id(1, choice, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_target(choice: int, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_target(multiplayer.get_remote_sender_id(), choice, revision)

func _handle_target(sender: int, choice: int, revision: int) -> void:
	if not is_host or not match_started or not turn_test_ready or move_phase != 9 or revision != action_revision or not can_act(sender, test_active_seat, match_seats) or bankrupt_seats.has(test_active_seat):
		print_verbose("[Target] DENY peer ", sender)
		return
	action_revision += 1
	target_requested.emit(test_active_seat, choice)


# Day 20.2: keep the transport and roster, reset only match state.
func _reset_match_runtime(revision_base: int) -> void:
	missing_peers.clear()
	waiting_seats.clear()
	assistants.clear()
	pending_claims.clear()
	recovery_waiting=false
	network_save_note=""
	network_save_pending=false
	_last_backup=-60000
	_full_revision = -1
	_full_state.clear()
	loaded_peers.clear()
	pending_debt.clear()
	pending_card.clear()
	pending_target.clear()
	bankrupt_seats.clear()
	purchase_again = false
	action_revision = revision_base
	move_phase = 0
	doubles_count = 0
	turn_test_ready = false
	test_active_seat = 0
	first_turn_seat = 0
	opening_pending = false
	opening_order.clear()
	test_turn = 1
	test_round = 1
	# Snapshot revisions stay monotonic for the lifetime of the connection.

func can_finish_transition() -> bool:
	return is_host and is_connected and match_started and turn_test_ready and move_phase == 6 and not returning and not recovery_waiting

func replay_online() -> void:
	if not can_finish_transition() or players.size() != match_seats.size() or not missing_peers.is_empty():
		return
	if not ResourceLoader.exists(main_scene_path, "PackedScene"):
		push_error("Replay: Main scene missing")
		return
	transition_finished_match.rpc(true, action_revision + 1)

func return_to_connected_lobby() -> void:
	if not can_finish_transition():
		return
	if not ResourceLoader.exists(lobby_scene_path, "PackedScene"):
		push_error("Return: Lobby scene missing")
		return
	if not missing_peers.is_empty(): _tick_seats(Time.get_ticks_msec())
	transition_finished_match.rpc(false, action_revision + 1)

@rpc("authority", "call_local", "reliable")
func transition_finished_match(replay: bool, revision_base: int) -> void:
	# Clients may not have received the final snapshot yet. Authority is the host.
	if not match_started or not is_connected or returning:
		return
	_reset_match_runtime(revision_base)
	if replay:
		set_status("Đang tải trận mới...")
		print_verbose("[Replay] Reloading match | Revision ", action_revision)
		_enter_match.call_deferred()
		return
	match_started = false
	lobby_config_locked = false
	match_seats.clear()
	match_names.clear()
	match_colors.clear()
	match_characters.clear()
	classic_seats.clear()
	for id in players:
		players[id]["ready"] = int(id) == 1
	set_status("Đã về phòng chờ - Kết nối được giữ nguyên")
	_enter_connected_lobby.call_deferred()

func _enter_connected_lobby() -> void:
	if not is_connected or match_started:
		return
	var error: Error = get_tree().change_scene_to_file(lobby_scene_path)
	if error != OK:
		push_error("Cannot load Lobby: " + str(error))
		disconnect_game()
		return
	if is_host:
		peer.refuse_new_connections = false
		receive_config.rpc(match_mode, match_minutes, match_starting_money, false,match_rules)
		sync_players()
	print_verbose("[Lobby] Returned without disconnect")


# Day 26.2: host measures application RTT without changing gameplay state.
func _process(_delta: float) -> void:
	var tick := Time.get_ticks_msec()
	if returning:
		return
	if recovering_client:
		_pump_reconnect(tick)
		return
	if is_host and match_started and not missing_peers.is_empty():
		_tick_seats(tick)
	if is_connecting and tick - connection_started_ms >= CONNECTION_TIMEOUT_MS:
		disconnect_game()
		set_status("Kết nối quá thời gian chờ. Hãy thử lại.")
		return
	if is_connected and not is_host and tick - last_host_probe_ms >= CONNECTION_TIMEOUT_MS:
		if match_started:
			_begin_client_recovery.call_deferred()
		else:
			disconnect_game()
			set_status("Không nhận phản hồi từ Host. Hãy kết nối lại.")
		return
	if is_host and is_connected and peer != null:
		for id in players.keys():
			if int(id) == 1 or missing_peers.has(id):
				continue
			if not peer_watch.has(id):
				peer_watch[id] = tick
			if tick - int(peer_watch[id]) >= CONNECTION_TIMEOUT_MS:
				if match_started and move_phase != 6:
					_hold_lost_peer(int(id))
				else:
					_remove_room_peer(int(id))
				if multiplayer.get_peers().has(int(id)):
					(multiplayer as SceneMultiplayer).disconnect_peer(int(id))
				return
	if not is_host or not is_connected or peer == null:
		return
	var now := tick
	if _latency_due >= 0 and now >= _latency_due:
		_publish_latency()
	if now < latency_next_probe:
		return
	latency_next_probe = now + LATENCY_INTERVAL_MS
	for id in latency_ms.keys():
		if not players.has(id) or now - int(latency_last_seen.get(id, 0)) >= LATENCY_TIMEOUT_MS:
			latency_ms.erase(id)
			latency_samples.erase(id)
			latency_last_seen.erase(id)
	for id in latency_pending.keys():
		if not players.has(id) or now - int(latency_pending[id]) >= LATENCY_TIMEOUT_MS:
			latency_pending.erase(id)
	for id in multiplayer.get_peers():
		if players.has(id) and not missing_peers.has(id) and not latency_pending.has(id):
			latency_pending[id] = now
			latency_probe.rpc_id(id, now)
	_queue_latency()


@rpc("authority", "call_remote", "reliable")
func latency_probe(nonce: int) -> void:
	if is_connected and not is_host:
		last_host_probe_ms = Time.get_ticks_msec()
		latency_reply.rpc_id(1, nonce)


@rpc("any_peer", "call_remote", "reliable")
func latency_reply(nonce: int) -> void:
	if not is_host or not is_connected:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not players.has(sender) or not latency_pending.has(sender) or int(latency_pending[sender]) != nonce:
		return
	latency_pending.erase(sender)
	peer_watch[sender] = Time.get_ticks_msec()
	var now := Time.get_ticks_msec()
	var rtt := now - nonce
	if rtt < 0 or rtt >= LATENCY_TIMEOUT_MS:
		return
	var samples:Array=latency_samples.get(sender,[])
	samples.append(rtt)
	if samples.size()>6: samples.pop_front()
	latency_samples[sender]=samples
	latency_ms[sender] = rtt
	latency_last_seen[sender] = now
	_queue_latency()


func _queue_latency() -> void:
	if _latency_due < 0:
		_latency_due = Time.get_ticks_msec()+LATENCY_BATCH_MS

func _publish_latency() -> void:
	_latency_due = -1
	var targets := multiplayer.get_peers()
	if targets == _last_targets and _last_latency == latency_ms and _published_samples==latency_samples: return
	_published_samples=latency_samples.duplicate(true)
	_last_targets = targets
	_last_latency = latency_ms.duplicate()
	latency_changed.emit()
	if not targets.is_empty() and is_connected and is_host:
		receive_latency.rpc(latency_ms,latency_samples)


@rpc("authority", "call_remote", "reliable")
func receive_latency(values: Dictionary,samples:Dictionary) -> void:
	if not is_connected or is_host:
		return
	latency_samples=samples.duplicate(true)
	latency_ms = values.duplicate()
	latency_changed.emit()


func seat_peer_id(seat: int) -> int:
	for id in match_seats:
		if int(match_seats[id]) == seat:
			return int(id)
	return -1


func update_latency_label(label: Label, id: int) -> void:
	var value := int(latency_ms.get(id, -1))
	var color := Color("#AAB8BC")
	label.text = "-- ms"
	var seat:int=match_seats.get(id,-1)
	if assistants.has(seat):
		label.text="AI tạm"
		color=Color("#ffcd7a")
	elif waiting_seats.has(seat):
		label.text="Chờ lại"
		color=Color("#ffa692")
	elif id == 1:
		label.text = "HOST"
		color = Color("#80D89B")
	elif value >= 0:
		label.text = "%s %d" % [("Tốt" if value<=150 else ("Vừa" if value<=300 else "Yếu")),value] if not match_started else "%d ms"%value
		color = Color("#80D89B") if value <= 150 else (Color("#EBC759") if value <= 300 else Color("#F07769"))
	label.add_theme_color_override("font_color", color)
