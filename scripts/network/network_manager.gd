
extends Node

signal players_changed
signal status_changed(message: String)
signal connection_changed

const DEFAULT_PORT: int = 8081
const MAX_PLAYERS: int = 6

var peer: WebSocketMultiplayerPeer

var players: Dictionary = {}

var local_player_name: String = "Người chơi"

var is_host: bool = false
var is_connected: bool = false
var is_connecting: bool = false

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
		"is_host": true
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

	var error: Error = peer.create_client(
		server_url
	)

	if error != OK:
		peer = null
		set_status("Không thể kết nối: %s" % error)
		return error

	multiplayer.multiplayer_peer = peer

	is_connecting = true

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

	players.erase(peer_id)

	sync_players()


func _on_connected_to_server() -> void:
	is_connected = true
	is_connecting = false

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

	if players.size() >= MAX_PLAYERS:
		peer.disconnect_peer(sender_id)
		return

	players[sender_id] = {
		"name": clean_name(player_name),
		"is_host": false
	}

	print(
		"[Network] Player registered: ",
		sender_id
	)

	sync_players()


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
