
extends Node3D

@onready var board = $Board

@onready var player_manager = $PlayerManager

@onready var dice_label: Label = \
	$UI/HUD/VBoxContainer/DiceLabel

@onready var roll_button: Button = \
	$UI/HUD/VBoxContainer/RollButton

@onready var position_label: Label = \
	$UI/HUD/VBoxContainer/PositionLabel

@onready var tile_name_label: Label = \
	$UI/HUD/VBoxContainer/TileNameLabel

@onready var tile_price_label: Label = \
	$UI/HUD/VBoxContainer/TilePriceLabel

var is_moving: bool = false


func _ready() -> void:
	dice_label.text = "Xúc xắc: 0"

	if board.tile_positions.size() != 40:
		roll_button.disabled = true
		push_error("Board is not ready")
		return

	if player_manager.get_player_count() == 0:
		roll_button.disabled = true
		push_error("PlayerManager is not ready")
		return

	roll_button.pressed.connect(roll_dice)

	player_manager.active_player_changed.connect(
		_on_active_player_changed
	)

	update_tile_info()

	print("[Main] Day 05 initialized")


func roll_dice() -> void:
	if is_moving:
		return

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	is_moving = true
	roll_button.disabled = true
	player_manager.is_moving = true

	var dice_1: int = randi_range(1, 6)
	var dice_2: int = randi_range(1, 6)
	var total: int = dice_1 + dice_2

	dice_label.text = "Xúc xắc: %d + %d = %d" % [
		dice_1, dice_2, total
	]

	print(
		"[Dice] ",
		player.player_name,
		" rolled ",
		total
	)

	await move_player(
		player.player_id,
		total
	)

	update_tile_info()

	is_moving = false
	player_manager.is_moving = false
	roll_button.disabled = false


func move_player(
	player_index: int,
	steps: int
) -> void:

	var player: PlayerData = \
		player_manager.get_player(player_index)

	if player == null:
		return

	var token: PlayerToken = \
		player_manager.tokens[player_index]

	if not is_instance_valid(token):
		return

	for i in range(steps):

		var new_position: int = (
			player.tile_position + 1
		) % board.tile_positions.size()

		var target: Vector3 = \
			board.tile_positions[new_position]

		var tween := create_tween()

		tween.tween_property(
			token,
			"global_position",
			board.to_global(target),
			0.18
		)

		await tween.finished

		player.set_tile_position(new_position)

		player_manager.refresh_token_positions()

		position_label.text = "Vị trí: %d" % \
			player.tile_position

	print(
		"[Movement] ",
		player.player_name,
		" landed on tile ",
		player.tile_position
	)


func update_tile_info() -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	var current_position: int = \
		player.tile_position

	var tile: Dictionary = \
		BoardDataManager.get_tile(current_position)

	position_label.text = "Vị trí: %d" % \
		current_position

	tile_name_label.text = str(
		tile.get("name", "Unknown")
	)

	var tile_type: String = str(
		tile.get("type", "")
	)

	match tile_type:
		"property", "station", "utility":
			tile_price_label.text = "Giá mua: $%d" % \
				int(tile.get("price", 0))

		"tax":
			tile_price_label.text = "Tiền thuế: $%d" % \
				int(tile.get("amount", 0))

		"start":
			tile_price_label.text = "Ô xuất phát"

		"chance":
			tile_price_label.text = "Rút thẻ Cơ Hội"

		"fortune":
			tile_price_label.text = "Rút thẻ Khí Vận"

		"jail":
			tile_price_label.text = "Thăm tù"

		"parking":
			tile_price_label.text = "Bãi đậu xe miễn phí"

		"go_to_jail":
			tile_price_label.text = "Đi đến nhà tù"

		_:
			tile_price_label.text = "Ô đặc biệt"

	print(
		"[TileInfo] ",
		player.player_name,
		" - Tile ",
		current_position,
		" - ",
		tile_name_label.text
	)


func _on_active_player_changed(
	_player_id: int
) -> void:

	dice_label.text = "Xúc xắc: 0"

	update_tile_info()

	var player: PlayerData = \
		player_manager.get_active_player()

	if player != null:
		print(
			"[Main] Active player: ",
			player.player_name
		)
