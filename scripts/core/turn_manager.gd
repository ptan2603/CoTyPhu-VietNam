
class_name TurnManager
extends Node
const Rules = preload("res://scripts/core/match_rules.gd")

signal state_changed(new_state: int)
signal game_finished(reason: String)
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
@onready var properties: PropertyManager = $"../PropertyManager"

enum GameMode { SURVIVAL, TIMED, FAST, WEALTH, DISTRICTS, ROUNDS, TEAMS }

@export var game_mode: GameMode = GameMode.SURVIVAL
@export_range(1, 180, 1) var time_limit_minutes: int = 60
var elapsed_seconds: float = 0.0
var time_expired: bool = false
var game_started: bool = false
var finish_reason: String = ""
var last_tick_ms: int = 0

var current_state: TurnState = TurnState.WAITING_ROLL

var first_turn_seat: int = 0
var turn_number: int = 1
var round_number: int = 1

var consecutive_doubles: int = 0
var rolled_double: bool = false

var status_message: String = "Chờ tung xúc xắc"


func _process(_delta: float) -> void:
	if game_started and current_state != TurnState.GAME_OVER:
		update_clock()


func update_clock() -> void:
	if not game_started or current_state == TurnState.GAME_OVER:
		return
	var now: int = Time.get_ticks_msec()
	if NetworkManager.recovery_blocks_gameplay() or (not NetworkManager.match_started and get_tree().has_meta("local_menu_open")):
		last_tick_ms = now
		return
	elapsed_seconds += float(now - last_tick_ms) / 1000.0
	last_tick_ms = now
	if game_mode == GameMode.TIMED and elapsed_seconds >= time_limit_minutes * 60:
		time_expired = true


func remaining_players() -> int:
	var count: int = 0
	for player in player_manager.players:
		if not player.is_bankrupt:
			count += 1
	return count


func finish_game(reason: String) -> void:
	if current_state == TurnState.GAME_OVER:
		return
	update_clock()
	finish_reason = reason
	game_started = false
	rolled_double = false
	consecutive_doubles = 0
	set_state(TurnState.GAME_OVER)
	set_message("Trò chơi kết thúc: " + reason)
	game_finished.emit(reason)


func start_game(first_seat: int = 0) -> void:
	elapsed_seconds = 0.0
	time_expired = false
	finish_reason = ""
	last_tick_ms = Time.get_ticks_msec()
	game_started = true
	turn_number = 1
	round_number = 1

	consecutive_doubles = 0
	rolled_double = false

	first_turn_seat = clampi(first_seat, 0, player_manager.get_player_count() - 1)
	player_manager.set_active_player(first_turn_seat)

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
		print_verbose(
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
	return NetworkManager.local_can_move_action(0) if NetworkManager.match_started else current_state == TurnState.WAITING_ROLL


func can_end_turn() -> bool:
	return NetworkManager.local_can_move_action(2) if NetworkManager.match_started else current_state == TurnState.WAITING_END_TURN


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

	rolled_double = dice_1 == dice_2 and Rules.active.extra

	if rolled_double and Rules.active.triple:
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

	var outcome := Rules.outcome(player_manager,properties)
	if not outcome.is_empty():
		finish_game(outcome.reason)
		return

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
	if NetworkManager.match_started:
		NetworkManager.submit_move_action(2)
		return
	if not can_end_turn():
		return

	if player_manager.is_moving:
		return

	var count: int = player_manager.get_player_count()

	update_clock()
	if remaining_players() <= 1:
		finish_game("survival")
		return

	var next_index: int = \
		player_manager.active_player_index

	for i in range(count):
		next_index = (next_index + 1) % count

		if next_index == first_turn_seat:
			if Rules.round_over(round_number):
				finish_game("round_limit")
				return
			if game_mode == GameMode.TIMED and time_expired:
				finish_game("time_limit")
				return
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
