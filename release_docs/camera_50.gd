extends "res://release_docs/hud_28.gd"
# Local sandbox. Exercises the production camera and movement without starting a turn.
var playing := false

func _ready() -> void:
	super()
	set_process(false)
	hud.roll.hide()
	hud.end.hide()
	hud.menu.hide()
	hud.history.hide()
	_preview()

func help() -> void:
	pass

func _preview() -> void:
	if playing: return
	playing = true
	var pm = game.player_manager
	pm.players[0].tile_position = 6
	pm.refresh_token_positions()
	var camera = game.get_node("Camera3D")
	camera.reset_view()
	camera.follow(pm.tokens[0],true)
	await get_tree().create_timer(2.0).timeout
	await game.move_player(0,8,false)
	await get_tree().create_timer(0.85).timeout
	await game.move_player(0,-5,false)
	await get_tree().create_timer(0.65).timeout
	game.gameplay_feedback.notice("R   Xem lại      •      C   Đổi camera      •      F8   Dừng",UI.GOLD,6.0)
	playing = false

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or playing: return
	var camera = game.get_node("Camera3D")
	if event.keycode == KEY_C: camera.enabled = not camera.enabled
	if event.keycode in [KEY_C,KEY_R]: _preview()
