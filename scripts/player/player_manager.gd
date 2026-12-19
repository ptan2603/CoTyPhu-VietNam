
extends Node
const Styles = preload("res://scripts/core/bot_styles.gd")
const City = preload("res://scripts/core/city_events.gd")
const Rules = preload("res://scripts/core/match_rules.gd")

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
var offline_bot_styles: Array[int] = []
var offline_bot_difficulty: int = 1

var classic_seats: Array = []
var character_ids: Array[int] = []
var is_moving: bool = false


func _ready() -> void:
	go_salary = Rules.active.salary
	# A soft front light on layer 2 keeps faces visible without brightening the map.
	var fill := DirectionalLight3D.new()
	fill.name = "PhoHoiFill"
	fill.light_cull_mask = 2
	fill.light_energy = 0.56
	fill.light_color = Color("#FFEADA")
	fill.rotation_degrees = Vector3(-30, -45, 0)
	add_child(fill)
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
		offline_bot_styles=Styles.assign(setup.get("bot_styles",[]),machines,not get_tree().has_meta("offline_restore"))
		for seat in range(player_count - machines, player_count):
			offline_bot_seats.append(seat)
		if setup.get("classic_seats") is Array:
			classic_seats = setup.classic_seats.slice(0,player_count)
		if setup.get("characters") is Array:
			character_ids = preload("res://scripts/pho_hoi/catalog.gd").assign_seats(setup["characters"], player_count)
	if NetworkManager.match_started:
		NetworkManager.social_changed.connect(_on_social)
	initialize_players()

func _on_social() -> void:
	if NetworkManager.social_messages.is_empty():
		return
	var last: Dictionary = NetworkManager.social_messages.back()
	var seat := int(NetworkManager.match_seats.get(last["peer_id"], -1))
	if seat >= 0 and seat < tokens.size() and last["kind"] == 2:
		if last["text"] == "Vẫy tay":
			tokens[seat].actor.gesture()
		elif last["text"] == "Vỗ tay":
			tokens[seat].actor.gesture(true)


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

	character_ids = preload("res://scripts/pho_hoi/catalog.gd").assign_seats(character_ids, count)
	for i in range(count):
		create_player(i)

	refresh_token_positions()
	update_active_token()

	players_initialized.emit()
	players_updated.emit()
	active_player_changed.emit(active_player_index)

	print_verbose(
		"[PlayerManager] Total players: ",
		players.size()
	)


func bot_style(seat:int) -> int:
	var index:=offline_bot_seats.find(seat)
	return offline_bot_styles[index] if index>=0 and index<offline_bot_styles.size() else -1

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

	data.character_id = NetworkManager.match_character(index) if NetworkManager.match_started else character_ids[index]
	if NetworkManager.match_started:
		data.classic_estate = NetworkManager.match_classic(index)
	elif index < classic_seats.size():
		data.classic_estate = classic_seats[index] is bool and classic_seats[index]
	elif get_tree().has_meta("offline_restore"):
		data.classic_estate = data.character_id >= 3
	data.data_changed.connect(
		_on_player_data_changed
	)

	players.append(data)

	var token := TOKEN_SCENE.instantiate() as PlayerToken

	token.name = "PlayerToken_%02d" % index

	players_root.add_child(token)

	token.setup(data)

	tokens.append(token)

	print_verbose(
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

	print_verbose(
		"[PlayerManager] ",
		data.player_name,
		" moved to tile ",
		new_position
	)


func refresh_token_positions() -> void:
	if board.tile_positions.size() != 40:
		push_error("Board positions are not ready")
		return

	# Preserve seat order within each tile, including the two jail zones.
	var groups: Dictionary = {}
	for i in range(tokens.size()):
		var data: PlayerData = players[i]
		tokens[i].visible = not data.is_bankrupt
		if data.is_bankrupt or data.tile_position < 0 or data.tile_position >= board.tile_positions.size():
			continue
		if not groups.has(data.tile_position):
			var occupants: Array[int] = []
			groups[data.tile_position] = occupants
		groups[data.tile_position].append(i)
	for tile_id: int in groups:
		var group: Array[int] = groups[tile_id]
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

			if tile_id % 10 != 0:
				# Leave the building strip free even when six players share a tile.
				offset.z *= 0.81
				offset.z += -0.195 if tile_id > 10 and tile_id < 30 else 0.195
			offset = offset.rotated(
				Vector3.UP,
				angle
			)

			var target: Vector3 = \
				board.to_global(tile_center + offset)

			tokens[player_index].fit_group(group.size())
			tokens[player_index].scale = Vector3.ONE * (1.30 if group.size() == 1 else (1.05 if group.size() == 2 else 0.84))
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
			token.fit_group(zone.size(), true)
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
	) * 0.50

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

	var reward:=City.salary(go_salary,player_index)
	if reward>0: City.spend(player_index,"double_go")
	player.add_money(reward)

	print_verbose(
		"[PlayerManager] ",
		player.player_name,
		" passed GO. Received $",
		reward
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

	print_verbose(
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

	print_verbose(
		"[Jail] ",
		player.player_name,
		" released from jail"
	)
