
extends Node

signal latency_changed
signal players_changed
signal status_changed(message: String)
signal connection_changed
signal match_config_changed
signal network_turn_changed(active_seat: int, turn: int, round_number: int)
signal movement_started(seat: int, d1: int, d2: int, steps: int)
signal movement_finished(seat: int, position: int, cash: int, stats: Dictionary, again: bool, purchase: bool, upgrade: bool, rent_blocked: bool, rent_message: String)
signal host_roll_requested(seat: int)
signal host_round_boundary

signal snapshot_received(data: Dictionary)
signal host_purchase_requested(seat: int, level: int)
signal purchase_retry
signal host_upgrade_requested(seat: int, wants_upgrade: bool)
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
var action_revision: int = 0
var move_phase: int = 0 # 0 roll, 1 moving, 2 end, 3 purchase, 4 upgrade, 5 debt hold
var doubles_count: int = 0
var loaded_peers: Dictionary = {}
var turn_test_ready: bool = false
var test_active_seat: int = 0
var test_turn: int = 1
var test_round: int = 1

var match_started: bool = false
var match_seats: Dictionary = {}
var match_names: Array[String] = []
var match_mode: int = 0
var match_minutes: int = 60
var main_scene_path: String = ""
var lobby_scene_path: String = ""
var returning: bool = false
var server_address: String = "ws://127.0.0.1:8081"

const DEFAULT_PORT: int = 8081
const MAX_PLAYERS: int = 6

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

const CONNECTION_TIMEOUT_MS: int = 20000
var connection_started_ms: int = 0
var last_host_probe_ms: int = 0
var peer_watch: Dictionary = {}

var status_message: String = "Chưa kết nối"


func _ready() -> void:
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


func host_game(
	player_name: String,
	port: int = DEFAULT_PORT
) -> Error:

	if OS.has_feature("web"):
		set_status("Trình duyệt chỉ hỗ trợ Join")
		return ERR_UNAVAILABLE

	disconnect_game()

	local_player_name = clean_name(player_name)

	peer = WebSocketMultiplayerPeer.new()

	var error: Error = peer.create_server(
		port,
		"0.0.0.0"
	)

	if error != OK:
		peer = null
		set_status("Không thể tạo phòng: %s" % error)
		return error

	multiplayer.multiplayer_peer = peer

	is_host = true
	is_connected = true

	players[1] = {
		"name": local_player_name,
		"is_host": true,
		"ready": true
	}

	set_status("Đã tạo phòng tại cổng %d" % port)

	players_changed.emit()
	connection_changed.emit()

	print("[Network] Server started: ", port)

	return OK


func join_game(
	player_name: String,
	server_url: String
) -> Error:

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


func disconnect_game() -> void:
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
	purchase_again = false
	action_revision = 0
	move_phase = 0
	doubles_count = 0
	turn_test_ready = false
	test_active_seat = 0
	test_turn = 1
	test_round = 1
	match_seats.clear()
	match_names.clear()
	match_mode = 0
	match_minutes = 60

	set_status("Chưa kết nối")

	players_changed.emit()
	connection_changed.emit()


func clean_name(value: String) -> String:
	var result: String = value.strip_edges()

	if result.is_empty():
		result = "Người chơi"

	return result.substr(0, 24)


func set_status(message: String) -> void:
	status_message = message

	status_changed.emit(message)


func _on_peer_connected(peer_id: int) -> void:
	print("[Network] Peer connected: ", peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[Network] Peer disconnected: ", peer_id)

	if not is_host:
		return

	peer_watch.erase(peer_id)
	if match_started and match_seats.has(peer_id):
		_abort_match.call_deferred("Người chơi đã mất kết nối. Trận đấu đã kết thúc.")
		return
	players.erase(peer_id)

	sync_players()


func _on_connected_to_server() -> void:
	is_connected = true
	is_connecting = false
	last_host_probe_ms = Time.get_ticks_msec()

	set_status("Đã kết nối đến máy chủ")

	connection_changed.emit()

	register_player.rpc_id(
		1,
		local_player_name
	)


func _on_connection_failed() -> void:
	disconnect_game()

	set_status("Kết nối thất bại")


func _on_server_disconnected() -> void:
	if match_started:
		_abort_match.call_deferred("Máy chủ đã ngắt kết nối. Trận đấu đã kết thúc.")
		return
	disconnect_game()

	set_status("Máy chủ đã ngắt kết nối")


@rpc("any_peer", "call_remote", "reliable")
func register_player(player_name: String) -> void:
	if not multiplayer.is_server():
		return

	var sender_id: int = \
		multiplayer.get_remote_sender_id()

	if sender_id == 1:
		return

	if players.has(sender_id):
		return

	if match_started or players.size() >= MAX_PLAYERS:
		peer.disconnect_peer(sender_id)
		return

	players[sender_id] = {
		"name": clean_name(player_name),
		"is_host": false,
		"ready": false
	}

	print(
		"[Network] Player registered: ",
		sender_id
	)

	sync_players()
	receive_config.rpc_id(sender_id, match_mode, match_minutes)


func sync_players() -> void:
	if not is_host:
		return

	receive_players.rpc(players)


@rpc("authority", "call_local", "reliable")
func receive_players(
	new_players: Dictionary
) -> void:

	players = new_players.duplicate(true)

	players_changed.emit()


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
	return is_host and is_connected and players.has(sender_id) and seats.has(sender_id) and int(seats[sender_id]) == active_player_id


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
	print(message)
	if sender_id == 1:
		set_status(message)
	else:
		receive_authority_test.rpc_id(sender_id, message)


@rpc("authority", "call_remote", "reliable")
func receive_authority_test(message: String) -> void:
	set_status(message)
	print(message)


func local_registered() -> bool:
	return is_connected and players.has(multiplayer.get_unique_id())

func toggle_ready() -> void:
	if not local_registered() or is_host or match_started:
		return
	var data: Dictionary = players[multiplayer.get_unique_id()]
	request_player_ready.rpc_id(1, not bool(data.get("ready", false)))

@rpc("any_peer", "call_remote", "reliable")
func request_player_ready(value: bool) -> void:
	if not is_host or not multiplayer.is_server() or match_started:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 1 or not players.has(sender):
		return
	players[sender]["ready"] = value
	sync_players()

func set_match_config(mode: int, minutes: int) -> void:
	if not is_host or match_started or not is_connected:
		return
	if mode not in [0, 1] or minutes < 1 or minutes > 180:
		return
	if mode == match_mode and minutes == match_minutes:
		return
	for id in players:
		if int(id) != 1:
			players[id]["ready"] = false
	receive_config.rpc(mode, minutes)
	sync_players()

@rpc("authority", "call_local", "reliable")
func receive_config(mode: int, minutes: int) -> void:
	match_mode = mode
	match_minutes = minutes
	match_config_changed.emit()

func can_start_match() -> bool:
	if not is_host or not is_connected or match_started or players.size() < 2:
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
	begin_match.rpc(build_seat_map(), players, match_mode, match_minutes, action_revision + 1)

@rpc("authority", "call_local", "reliable")
func begin_match(seats: Dictionary, roster: Dictionary, mode: int, minutes: int, revision_base: int) -> void:
	if match_started or not is_connected:
		return
	_reset_match_runtime(revision_base)
	match_started = true
	match_seats = seats.duplicate(true)
	match_names.clear()
	match_names.resize(seats.size())
	for id in seats:
		match_names[int(seats[id])] = str(roster[id]["name"])
	match_mode = mode
	match_minutes = minutes
	if is_host:
		multiplayer.multiplayer_peer.refuse_new_connections = true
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
	disconnect_game()
	set_status(reason)
	var error: Error = get_tree().change_scene_to_file(lobby_scene_path)
	if error != OK:
		push_error("Cannot return to Lobby: " + str(error))
	returning = false

func leave_match() -> void:
	_abort_match.call_deferred()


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
	if not match_started or turn_test_ready or not match_seats.has(sender) or not players.has(sender):
		return
	loaded_peers[sender] = true
	print("[SceneReady] ", loaded_peers.size(), "/", match_seats.size())
	if loaded_peers.size() == match_seats.size():
		receive_test_turn.rpc(0, 1, 1)

@rpc("authority", "call_local", "reliable")
func receive_test_turn(active_seat: int, turn: int, round_number: int) -> void:
	if not match_started or not is_connected:
		return
	turn_test_ready = true
	move_phase = 0
	doubles_count = 0
	action_revision += 1
	test_active_seat = active_seat
	test_turn = turn
	test_round = round_number
	print("[NetworkTurn] Seat ", active_seat, " | Turn ", turn, " | Round ", round_number)
	network_turn_changed.emit(active_seat, turn, round_number)


func local_can_move_action(phase: int) -> bool:
	return match_started and is_connected and turn_test_ready and not bankrupt_seats.has(test_active_seat) and move_phase == phase and int(match_seats.get(multiplayer.get_unique_id(), -1)) == test_active_seat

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
		print("[Move] DENY peer ", sender)
		return
	if phase == 0:
		move_phase = 1
		host_roll_requested.emit(test_active_seat)
	else:
		advance_solvent_turn()

@rpc("authority", "call_local", "reliable")
func receive_movement(seat: int, d1: int, d2: int, steps: int) -> void:
	if not match_started or not turn_test_ready:
		return
	move_phase = 1
	action_revision += 1
	movement_started.emit(seat, d1, d2, steps)

@rpc("authority", "call_local", "reliable")
func receive_movement_end(seat: int, position: int, cash: int, stats: Dictionary, again: bool, purchase: bool, upgrade: bool, rent_blocked: bool, rent_message: String, special: bool = false) -> void:
	if not match_started or not turn_test_ready:
		return
	purchase_again = again
	move_phase = 8 if special else 5 if rent_blocked else (3 if purchase else (4 if upgrade else (0 if again else 2)))
	action_revision += 1
	movement_finished.emit(seat, position, cash, stats, again, purchase, upgrade, rent_blocked, rent_message)


func publish_snapshot(data: Dictionary) -> void:
	if not is_host or not match_started or not turn_test_ready or move_phase == 1:
		return
	snapshot_revision += 1
	data["revision"] = snapshot_revision
	receive_snapshot.rpc(data)

@rpc("authority", "call_remote", "reliable")
func receive_snapshot(data: Dictionary) -> void:
	if is_host or not match_started or not turn_test_ready or move_phase == 1:
		return
	if int(data.get("schema_version", 0)) != 2 or int(data.get("revision", 0)) <= snapshot_revision:
		return
	snapshot_revision = int(data["revision"])
	snapshot_received.emit(data)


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
		print("[Purchase] DENY peer ", sender)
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


func submit_upgrade(wants_upgrade: bool) -> void:
	if not local_can_move_action(4):
		return
	if is_host:
		_handle_upgrade(1, wants_upgrade, action_revision)
	else:
		request_upgrade.rpc_id(1, wants_upgrade, action_revision)

@rpc("any_peer", "call_remote", "reliable")
func request_upgrade(wants_upgrade: bool, revision: int) -> void:
	if is_host and multiplayer.is_server():
		_handle_upgrade(multiplayer.get_remote_sender_id(), wants_upgrade, revision)

func _handle_upgrade(sender: int, wants_upgrade: bool, revision: int) -> void:
	if not is_host or not match_started or not turn_test_ready or move_phase != 4 or revision != action_revision or not can_act(sender, test_active_seat, match_seats):
		print("[Upgrade] DENY peer ", sender)
		return
	host_upgrade_requested.emit(test_active_seat, wants_upgrade)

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
		if next == 0:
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
		print("[Debt] DENY peer ", sender)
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
	if not local_can_move_action(7 if choice == 2 else 0):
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
	if not is_host or not match_started or not turn_test_ready or choice not in [0, 1, 2] or revision != action_revision or move_phase != (7 if choice == 2 else 0) or not can_act(sender, test_active_seat, match_seats) or bankrupt_seats.has(test_active_seat):
		print("[Special] DENY peer ", sender)
		return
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
		print("[Target] DENY peer ", sender)
		return
	action_revision += 1
	target_requested.emit(test_active_seat, choice)


# Day 20.2: keep the transport and roster, reset only match state.
func _reset_match_runtime(revision_base: int) -> void:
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
	test_turn = 1
	test_round = 1
	# Snapshot revisions stay monotonic for the lifetime of the connection.

func can_finish_transition() -> bool:
	return is_host and is_connected and match_started and turn_test_ready and move_phase == 6 and not returning

func replay_online() -> void:
	if not can_finish_transition():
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
	transition_finished_match.rpc(false, action_revision + 1)

@rpc("authority", "call_local", "reliable")
func transition_finished_match(replay: bool, revision_base: int) -> void:
	# Clients may not have received the final snapshot yet. Authority is the host.
	if not match_started or not is_connected or returning:
		return
	_reset_match_runtime(revision_base)
	if replay:
		set_status("Đang tải trận mới...")
		print("[Replay] Reloading match | Revision ", action_revision)
		_enter_match.call_deferred()
		return
	match_started = false
	match_seats.clear()
	match_names.clear()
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
		sync_players()
	print("[Lobby] Returned without disconnect")


# Day 26.2: host measures application RTT without changing gameplay state.
func _process(_delta: float) -> void:
	var tick := Time.get_ticks_msec()
	if returning:
		return
	if is_connecting and tick - connection_started_ms >= CONNECTION_TIMEOUT_MS:
		disconnect_game()
		set_status("Kết nối quá thời gian chờ. Hãy thử lại.")
		return
	if is_connected and not is_host and tick - last_host_probe_ms >= CONNECTION_TIMEOUT_MS:
		if match_started:
			_abort_match.call_deferred("Không nhận phản hồi từ Host. Trận đấu đã kết thúc.")
		else:
			disconnect_game()
			set_status("Không nhận phản hồi từ Host. Hãy kết nối lại.")
		return
	if is_host and is_connected and peer != null:
		for id in players.keys():
			if int(id) == 1:
				continue
			if not peer_watch.has(id):
				peer_watch[id] = tick
			if tick - int(peer_watch[id]) >= CONNECTION_TIMEOUT_MS:
				if match_started:
					_abort_match.call_deferred("Người chơi không phản hồi. Trận đấu đã kết thúc.")
					return
				players.erase(id)
				peer_watch.erase(id)
				peer.disconnect_peer(int(id))
				sync_players()
	if not is_host or not is_connected or peer == null:
		return
	var now := Time.get_ticks_msec()
	if now < latency_next_probe:
		return
	latency_next_probe = now + LATENCY_INTERVAL_MS
	for id in latency_ms.keys():
		if not players.has(id) or now - int(latency_last_seen.get(id, 0)) >= LATENCY_TIMEOUT_MS:
			latency_ms.erase(id)
			latency_last_seen.erase(id)
	for id in latency_pending.keys():
		if not players.has(id) or now - int(latency_pending[id]) >= LATENCY_TIMEOUT_MS:
			latency_pending.erase(id)
	for id in multiplayer.get_peers():
		if players.has(id) and not latency_pending.has(id):
			latency_pending[id] = now
			latency_probe.rpc_id(id, now)
	_publish_latency()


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
	latency_ms[sender] = rtt
	latency_last_seen[sender] = now
	print("[RTT] ", players[sender].get("name", "Player"), ": ", rtt, " ms")
	_publish_latency()


func _publish_latency() -> void:
	latency_changed.emit()
	if not multiplayer.get_peers().is_empty():
		receive_latency.rpc(latency_ms)


@rpc("authority", "call_remote", "reliable")
func receive_latency(values: Dictionary) -> void:
	if not is_connected or is_host:
		return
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
	if id == 1:
		label.text = "HOST"
		color = Color("#80D89B")
	elif value >= 0:
		label.text = "%d ms" % value
		color = Color("#80D89B") if value <= 150 else (Color("#EBC759") if value <= 300 else Color("#F07769"))
	label.add_theme_color_override("font_color", color)
