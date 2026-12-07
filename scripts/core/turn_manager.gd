
class_name TurnManager
extends Node

signal state_changed(new_state: int)
signal turn_changed
signal message_changed(message: String)

enum TurnState {
	WAITING_ROLL,
	ROLLING,
	MOVING,
	RESOLVING_TILE,
	WAITING_END_TURN,
	GAME_OVER
}

@onready var player_manager = $"../PlayerManager"

var current_state: TurnState = TurnState.WAITING_ROLL

var turn_number: int = 1
var round_number: int = 1

var consecutive_doubles: int = 0
var rolled_double: bool = false

var status_message: String = "Chờ tung xúc xắc"


func start_game() -> void:
	turn_number = 1
	round_number = 1

	consecutive_doubles = 0
	rolled_double = false

	player_manager.set_active_player(0)

	start_turn()


func start_turn() -> void:
	consecutive_doubles = 0
	rolled_double = false

	set_message("Chờ tung xúc xắc")

	set_state(TurnState.WAITING_ROLL)

	turn_changed.emit()

	var player: PlayerData = \
		player_manager.get_active_player()

	if player != null:
		print(
			"[TurnManager] Round: ",
			round_number,
			" - Turn: ",
			turn_number,
			" - ",
			player.player_name
		)


func set_state(new_state: TurnState) -> void:
	current_state = new_state

	state_changed.emit(current_state)


func set_message(message: String) -> void:
	status_message = message

	message_changed.emit(message)


func can_roll() -> bool:
	return current_state == TurnState.WAITING_ROLL


func can_end_turn() -> bool:
	return current_state == TurnState.WAITING_END_TURN


func begin_roll() -> bool:
	if not can_roll():
		return false

	set_state(TurnState.ROLLING)

	set_message("Đang tung xúc xắc...")

	return true


func register_dice(
	dice_1: int,
	dice_2: int
) -> bool:

	rolled_double = dice_1 == dice_2

	if rolled_double:
		consecutive_doubles += 1
	else:
		consecutive_doubles = 0

	# Tra ve true neu tung doi 3 lan
	return consecutive_doubles >= 3


func begin_movement() -> void:
	set_state(TurnState.MOVING)

	set_message("Quân cờ đang di chuyển...")


func begin_tile_resolution() -> void:
	set_state(TurnState.RESOLVING_TILE)

	set_message("Đang xử lý ô đất...")


func finish_action(
	force_end: bool = false
) -> void:

	if force_end:
		rolled_double = false
		consecutive_doubles = 0

	if rolled_double:
		set_message("Xúc xắc đôi! Được tung thêm")

		set_state(TurnState.WAITING_ROLL)
	else:
		set_message("Có thể kết thúc lượt")

		set_state(TurnState.WAITING_END_TURN)


func end_turn() -> void:
	if not can_end_turn():
		return

	if player_manager.is_moving:
		return

	var count: int = player_manager.get_player_count()

	var remaining_players: int = 0

	for player in player_manager.players:
		if not player.is_bankrupt:
			remaining_players += 1

	if remaining_players <= 1:
		set_message("Trò chơi kết thúc")

		set_state(TurnState.GAME_OVER)

		return

	var next_index: int = \
		player_manager.active_player_index

	for i in range(count):
		next_index += 1

		if next_index >= count:
			next_index = 0
			round_number += 1

		var next_player: PlayerData = \
			player_manager.get_player(next_index)

		if next_player == null:
			continue

		if next_player.is_bankrupt:
			continue

		player_manager.set_active_player(next_index)

		turn_number += 1

		start_turn()

		return


func get_state_text() -> String:
	match current_state:
		TurnState.WAITING_ROLL:
			return "Chờ tung xúc xắc"

		TurnState.ROLLING:
			return "Đang tung xúc xắc"

		TurnState.MOVING:
			return "Đang di chuyển"

		TurnState.RESOLVING_TILE:
			return "Đang xử lý ô đất"

		TurnState.WAITING_END_TURN:
			return "Chờ kết thúc lượt"

		TurnState.GAME_OVER:
			return "Trò chơi kết thúc"

	return "Unknown"
