
extends Node3D

@onready var board = $Board

@onready var player_token: MeshInstance3D = \
	$Players/PlayerToken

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

var current_position: int = 0
var is_moving: bool = false


func _ready() -> void:
	dice_label.text = "Xúc xắc: 0"

	if board.tile_positions.size() != 40:
		roll_button.disabled = true
		push_error("Board is not ready")
		return

	roll_button.pressed.connect(roll_dice)

	update_player_position()
	update_tile_info()


func roll_dice() -> void:
	if is_moving:
		return

	is_moving = true
	roll_button.disabled = true

	var dice_1: int = randi_range(1, 6)
	var dice_2: int = randi_range(1, 6)
	var total: int = dice_1 + dice_2

	dice_label.text = "Xúc xắc: %d + %d = %d" % [
		dice_1, dice_2, total
	]

	await move_player(total)

	update_tile_info()

	is_moving = false
	roll_button.disabled = false


func move_player(steps: int) -> void:
	for i in range(steps):
		current_position = (
			current_position + 1
		) % board.tile_positions.size()

		var target: Vector3 = \
			board.tile_positions[current_position]

		target.y += 0.3

		var tween := create_tween()

		tween.tween_property(
			player_token,
			"global_position",
			board.to_global(target),
			0.18
		)

		await tween.finished

		position_label.text = "Vị trí: %d" % \
			current_position


func update_player_position() -> void:
	var target: Vector3 = \
		board.tile_positions[current_position]

	target.y += 0.3

	player_token.global_position = \
		board.to_global(target)


func update_tile_info() -> void:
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
		"Player landed on: ",
		current_position,
		" - ",
		tile_name_label.text
	)
