
extends Node3D

@onready var board = $Board

@onready var player_token: MeshInstance3D = \
	$Players/PlayerToken

@onready var dice_label: Label = \
	$UI/HUD/VBoxContainer/DiceLabel

@onready var roll_button: Button = \
	$UI/HUD/VBoxContainer/RollButton

var current_position: int = 0
var is_moving: bool = false

func _ready() -> void:
	roll_button.pressed.connect(roll_dice)
	update_player_position()


func roll_dice() -> void:
	if is_moving:
		return

	is_moving = true
	roll_button.disabled = true

	var dice_1: int = randi_range(1, 6)
	var dice_2: int = randi_range(1, 6)
	var total: int = dice_1 + dice_2

	dice_label.text = "Dice: %d + %d = %d" % [
		dice_1, dice_2, total
	]

	await move_player(total)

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

	print("Player position: ", current_position)


func update_player_position() -> void:
	var target: Vector3 = \
		board.tile_positions[current_position]

	target.y += 0.3

	player_token.global_position = board.to_global(target)
