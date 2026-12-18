extends Node
# Standalone editor scene. Only temporary demo data is used.
const UI = preload("res://scripts/ui/ui_theme.gd")
var game: Node
var hud: Control
var seats := 6
var samples := 0
var demo_status := false

func _ready() -> void:
	game = preload("res://scenes/main/main.tscn").instantiate()
	game.visual_preview = true
	game.get_node("PlayerManager").player_count = seats
	add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.turn_manager.set_process(false)
	game.turn_manager.game_mode = TurnManager.GameMode.TIMED
	hud = game.player_hud
	hud.roll.pressed.disconnect(game.roll_dice)
	hud.roll.pressed.connect(roll_example)
	hud.end.pressed.disconnect(game.turn_manager.end_turn)
	hud.end.pressed.connect(next_example)
	hud.menu.pressed.disconnect(game._toggle_pause_menu)
	hud.menu.text = "Trợ giúp"
	hud.menu.tooltip_text = "Phím tắt của cảnh xem trước"
	hud.menu.pressed.connect(help)
	var pm = game.player_manager
	for i in seats:
		var player: PlayerData = pm.players[i]
		player.player_name = ["Tân","Mai","Minh Anh","Mèo Chớp","Nữ Hoàng Nile","Khách Phố Hội"][i]
		player.money = 1810-i*179
		player.tile_position = [6,13,21,32,17,36][i]
		var tile: int = [1,3,11,14,23,39][i]
		game.property_manager.property_owners[tile] = i
		player.add_property(tile)
		game.building_manager.building_levels[tile] = i%4+1
		game.building_manager.update_building_model(tile,false)
		game.property_effects._refresh(tile)
	pm.refresh_token_positions()
	pm.players_updated.emit()
	game.gameplay_feedback.sync_color_groups()
	game.roll_button.disabled = false
	game._refresh_auto_action("roll")
	help()

func help() -> void:
	game.gameplay_feedback.notice("1  Đổi lượt     2  Tung đôi     3  Trả tiền\n4  Tù / phá sản      F8  Thoát xem thử",UI.GOLD,5.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: next_example()
			KEY_2: roll_example()
			KEY_3: pay_example()
			KEY_4: status_example()

func _process(_delta: float) -> void:
	if hud.showing_dice: return
	if game.turn_manager.can_end_turn():
		game._refresh_auto_end()
		if game.auto_end_remaining_ms() == 0: next_example()
	else:
		game._refresh_auto_action("roll")
		if game.auto_action_remaining_ms() == 0: game.auto_action_deadline = 0

func next_example() -> void:
	if hud.showing_dice: return
	var pm = game.player_manager
	pm.set_active_player((pm.active_player_index+1)%(seats-2 if demo_status else seats))
	game.turn_manager.turn_number += 1
	if pm.active_player_index == 0: game.turn_manager.round_number += 1
	game.turn_manager.set_state(TurnManager.TurnState.WAITING_ROLL)
	game.roll_button.disabled = false
	game._refresh_auto_action("roll")
	game.gameplay_feedback.observe(false)

func roll_example() -> void:
	if hud.showing_dice: return
	samples = samples%6+1
	hud.animate_dice(samples,samples,game.DICE_ANIMATION_TIME)
	game.turn_manager.set_state(TurnManager.TurnState.WAITING_END_TURN)
	game.auto_end_deadline = 0

func pay_example() -> void:
	var pm = game.player_manager
	var a := 0 if pm.players[0].money >= 150 else 1
	pm.players[a].money -= 150
	pm.players[1-a].money += 150
	pm.players_updated.emit()
	game.gameplay_feedback.payment(a,1-a,150)
	game.gameplay_feedback.observe(false)
	game.gameplay_feedback.notice("%s trả $150 cho %s" % [pm.players[a].player_name,pm.players[1-a].player_name],UI.GOLD)

func status_example() -> void:
	if hud.showing_dice: return
	demo_status = not demo_status
	var pm = game.player_manager
	if pm.active_player_index >= seats-2: pm.set_active_player(0)
	pm.players[seats-2].is_in_jail = demo_status
	pm.players[seats-2].tile_position = 10 if demo_status else 17
	pm.players[seats-1].is_bankrupt = demo_status
	pm.refresh_token_positions()
	pm.players_updated.emit()
	game.gameplay_feedback.observe(false)
