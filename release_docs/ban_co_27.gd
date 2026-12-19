extends Node
# Editor gallery only. No lobby, turn automation, player files or network traffic.
const UI = preload("res://scripts/ui/ui_theme.gd")
var game: Node
var bar: HBoxContainer
var lens: Panel
var actions: Array[Button] = []

func _ready() -> void:
	game = preload("res://scenes/main/main.tscn").instantiate()
	game.visual_preview = true
	add_child(game)
	game.turn_manager.game_started = false
	game.set_process_input(false)
	game.set_process(false)
	game.get_node("UI").hide()
	game.gameplay_feedback.hide()
	game.gameplay_feedback.set_process(false)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	bar = HBoxContainer.new()
	bar.theme = UI.night()
	bar.add_theme_constant_override("separation",10)
	overlay.add_child(bar)
	var group := ButtonGroup.new()
	var titles := ["1   Bàn trống","2   Xây phố","3   Hiệu ứng","4   Chọn ô"]
	for i in 4:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.button_group = group
		btn.text = titles[i]
		btn.custom_minimum_size = Vector2(161,48)
		btn.pressed.connect(present.bind(i))
		btn.add_theme_stylebox_override("pressed",UI.night_panel(Color("#F7C46B"),12,Color.TRANSPARENT,6))
		btn.add_theme_color_override("font_pressed_color",UI.NIGHT_INK)
		btn.add_theme_color_override("font_hover_pressed_color",UI.NIGHT_INK)
		btn.add_theme_color_override("font_focus_color",UI.NIGHT_INK)
		bar.add_child(btn)
		actions.append(btn)
	var hint := Label.new()
	hint.text = "   Shift  ·  Đọc ô"
	hint.add_theme_font_size_override("font_size",18)
	hint.add_theme_color_override("font_color",UI.GOLD)
	bar.add_child(hint)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_MINSIZE,7)
	get_viewport().size_changed.connect(_fit)
	_fit()
	lens = preload("res://scripts/board/tile_reader.gd").new()
	lens.attach(overlay,game)
	present(1)

func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	bar.pivot_offset = Vector2(bar.size.x*0.5,0)
	bar.scale = Vector2.ONE*minf(1.0,minf(extent.y/950.0,extent.x/(bar.size.x+30.0)))

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
		present(event.keycode-KEY_1)

func present(mode: int) -> void:
	for button in actions: button.set_pressed_no_signal(false)
	actions[mode].set_pressed_no_signal(true)
	game.board.clear_selection_visuals()
	var props: Node = game.property_manager
	var buildings: Node = game.building_manager
	var fx: Node = game.property_effects
	props.property_owners.clear()
	buildings.building_levels.clear()
	fx.festival_tile = -1
	fx.storms.clear()
	fx.outages.clear()
	fx.shields.clear()
	for player in game.player_manager.players:
		player.owned_properties.clear()
	if mode != 0:
		var samples := {1:[0,1],3:[0,2],5:[1,0],8:[2,0],11:[0,3],12:[3,0],14:[1,2],16:[2,1],18:[2,2],19:[2,3],23:[3,4],25:[2,0],28:[0,0],31:[3,0],34:[0,3],35:[1,0],37:[1,1],39:[1,4]}
		for id in samples:
			var owner: int = samples[id][0]
			props.property_owners[id] = owner
			game.player_manager.get_player(owner).add_property(id)
			if samples[id][1]>0: buildings.building_levels[id] = samples[id][1]
	if mode == 2:
		fx.festival_tile = 3
		fx.festival_multiplier = 4.5
		fx.storms[23] = 4
		fx.shields[11] = true
		fx.outages[34] = 4
	for id in 40:
		if props.is_purchasable(id):
			buildings.update_building_model(id,false)
			fx._refresh(id)
	game.gameplay_feedback.sync_color_groups()
	for i in game.player_manager.players.size():
		game.player_manager.players[i].tile_position = [6,13,21,32][i]
	game.player_manager.refresh_token_positions()
	game.get_node("Players").visible = mode != 0
	if mode == 3:
		var ids: Array[int] = [1,3,11,28,34]
		var picks: Array[int] = [3,34]
		game.board.show_selection_visuals(ids,picks)
