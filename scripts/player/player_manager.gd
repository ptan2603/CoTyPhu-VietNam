
extends Node

signal players_initialized
signal players_updated
signal active_player_changed(player_id: int)

const TOKEN_SCENE = preload(
	"res://scenes/player/player_token.tscn"
)

@export_range(2, 6, 1) var player_count: int = 4
@export var starting_money: int = 1500
@export var go_salary: int = 200

@onready var board = $"../Board"
@onready var players_root: Node3D = $"../Players"

var players: Array[PlayerData] = []
var tokens: Array[PlayerToken] = []

var active_player_index: int = 0
var offline_profile_name: String = ""
var offline_profile_id: String = ""
var offline_bot_seats: Array[int] = []
var offline_bot_difficulty: int = 1

var is_moving: bool = false


func _ready() -> void:
	if NetworkManager.match_started:
		player_count = NetworkManager.match_names.size()
		starting_money = NetworkManager.match_starting_money
	elif get_tree().has_meta("offline_setup"):
		var setup: Dictionary = get_tree().get_meta("offline_setup")
		offline_profile_name = str(setup.get("profile_name", "")).left(24)
		offline_profile_id = str(setup.get("profile_id", ""))
		player_count = clampi(int(setup.get("count", 4)), 2, 6)
		starting_money = clampi(int(setup.get("starting_money", starting_money)), NetworkManager.MIN_STARTING_MONEY, NetworkManager.MAX_STARTING_MONEY)
		var legacy_count: int = 1 if bool(setup.get("bot_last_seat", false)) else 0
		var machines: int = clampi(int(setup.get("bot_count", legacy_count)), 0, player_count - 1)
		offline_bot_difficulty = clampi(int(setup.get("bot_difficulty", 1)), 0, 2)
		for seat in range(player_count - machines, player_count):
			offline_bot_seats.append(seat)
	initialize_players()


func initialize_players() -> void:
	for token in tokens:
		if is_instance_valid(token):
			token.queue_free()

	players.clear()
	tokens.clear()

	active_player_index = 0

	var count: int = clampi(
		player_count,
		2,
		6
	)

	for i in range(count):
		create_player(i)

	refresh_token_positions()
	update_active_token()

	players_initialized.emit()
	players_updated.emit()
	active_player_changed.emit(active_player_index)

	print(
		"[PlayerManager] Total players: ",
		players.size()
	)


func _offline_name(index: int) -> String:
	var bot_index := offline_bot_seats.find(index)
	if index == 0 and not offline_profile_name.is_empty():
		return offline_profile_name
	var default_name := "Máy %d" % (bot_index + 1) if bot_index >= 0 else "Người chơi %d" % (index + 1)
	return default_name + (" (Máy)" if bot_index >= 0 else " (Khách)") if default_name.nocasecmp_to(offline_profile_name) == 0 else default_name


func create_player(index: int) -> void:
	var data := PlayerData.new(
		index,
		NetworkManager.match_names[index] if NetworkManager.match_started else _offline_name(index),
		NetworkManager.TOKEN_COLORS[NetworkManager.match_color_index(index) if NetworkManager.match_started else index],
		starting_money
	)

	data.data_changed.connect(
		_on_player_data_changed
	)

	players.append(data)

	var token := TOKEN_SCENE.instantiate() as PlayerToken

	token.name = "PlayerToken_%02d" % index

	players_root.add_child(token)

	token.setup(data)

	tokens.append(token)

	print(
		"[PlayerManager] Created: ",
		data.player_name,
		" - Money: ",
		data.money
	)


func get_player(index: int) -> PlayerData:
	if index < 0 or index >= players.size():
		return null

	return players[index]


func get_active_player() -> PlayerData:
	return get_player(active_player_index)


func get_player_count() -> int:
	return players.size()


func set_active_player(index: int) -> void:
	if is_moving:
		return

	if index < 0 or index >= players.size():
		return

	active_player_index = index

	update_active_token()

	active_player_changed.emit(index)
	players_updated.emit()


func select_next_player() -> void:
	if is_moving:
		return

	if players.is_empty():
		return

	var next_index: int = (
		active_player_index + 1
	) % players.size()

	set_active_player(next_index)


func update_active_token() -> void:
	for i in range(tokens.size()):
		tokens[i].set_active(
			i == active_player_index
		)


func move_player(
	index: int,
	steps: int
) -> void:

	if is_moving:
		return

	var data: PlayerData = get_player(index)

	if data == null:
		return

	var new_position: int = posmod(
		data.tile_position + steps,
		40
	)

	data.set_tile_position(new_position)

	refresh_token_positions()

	print(
		"[PlayerManager] ",
		data.player_name,
		" moved to tile ",
		new_position
	)


func refresh_token_positions() -> void:
	if board.tile_positions.size() != 40:
		push_error("Board positions are not ready")
		return

	for i in range(tokens.size()):
		tokens[i].visible = not players[i].is_bankrupt

	for tile_id in range(40):
		var group: Array[int] = []

		for i in range(players.size()):
			if not players[i].is_bankrupt and players[i].tile_position == tile_id:
				group.append(i)

		if tile_id == 10:
			_refresh_jail_tokens(group)
			continue

		for slot in range(group.size()):
			var player_index: int = group[slot]

			var tile_center: Vector3 = \
				board.tile_positions[tile_id]

			var offset: Vector3 = \
				get_token_offset(slot, group.size())

			var angle: float = deg_to_rad(
				board.get_tile_rotation(tile_id)
			)

			offset = offset.rotated(
				Vector3.UP,
				angle
			)

			var target: Vector3 = \
				board.to_global(tile_center + offset)

			tokens[player_index].scale = Vector3.ONE * (1.30 if group.size() <= 2 else 1.10)
			tokens[player_index].global_position = target


func _refresh_jail_tokens(group: Array[int]) -> void:
	var inmates: Array[int] = []
	var visitors: Array[int] = []
	for index in group:
		if players[index].is_in_jail:
			inmates.append(index)
		else:
			visitors.append(index)
	for jailed in [true, false]:
		var zone: Array[int] = inmates if jailed else visitors
		for slot in range(zone.size()):
			var token: PlayerToken = tokens[zone[slot]]
			token.scale = Vector3.ONE * 0.70
			var offset: Vector3 = board.get_jail_token_offset(slot, zone.size(), jailed)
			token.global_position = board.to_global(board.tile_positions[10] + offset)


func get_token_offset(
	slot: int,
	total: int
) -> Vector3:

	if total == 1:
		return Vector3.ZERO

	var column: int = slot % 2
	var row: int = floori(float(slot) / 2.0)

	var rows: int = ceili(float(total) / 2.0)

	var offset_x: float = (
		float(column) - 0.5
	) * 0.46

	var offset_z: float = (
		float(row) - float(rows - 1) / 2.0
	) * 0.48

	return Vector3(
		offset_x,
		0.0,
		offset_z
	)


func _on_player_data_changed() -> void:
	for i in range(tokens.size()):
		if players[i].is_bankrupt and tokens[i].visible:
			tokens[i].hide()
	players_updated.emit()


func reward_pass_go(player_index: int) -> void:
	var player: PlayerData = get_player(player_index)

	if player == null:
		return

	player.add_money(go_salary)

	print(
		"[PlayerManager] ",
		player.player_name,
		" passed GO. Received $",
		go_salary
	)



func send_player_to_jail(player_index: int) -> void:
	var player: PlayerData = get_player(player_index)

	if player == null:
		return

	if not player.is_in_jail:
		player.record_stat("jail_entries")
	player.is_in_jail = true
	player.jail_turns = 0

	player.set_tile_position(10)

	refresh_token_positions()
	
	player.data_changed.emit()

	print(
		"[Jail] ",
		player.player_name,
		" | is_in_jail = ",
		player.is_in_jail
	)
	

func release_player_from_jail(
	player_id: int
) -> void:

	var player: PlayerData = \
		get_player(player_id)

	if player == null:
		return

	player.is_in_jail = false
	player.jail_turns = 0
	refresh_token_positions()

	player.data_changed.emit()

	print(
		"[Jail] ",
		player.player_name,
		" released from jail"
	)
