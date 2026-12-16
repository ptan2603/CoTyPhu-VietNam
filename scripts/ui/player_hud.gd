extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")

var game: Node
var roll: Button
var end: Button
var clock: Label
var clock_box: PanelContainer
var top_bar: HBoxContainer
var menu: Button
var chat: Button
var chat_unread: int = 0
var round_label: Label
var dice_view: Control
var dice_values: Array[int] = [1, 1]
var dice_angle: float = 0.0
var dice_total: int = 0
var dice_animation: Tween
var showing_dice: bool = false
var fps_label: Label
var fps_elapsed: float = 1.0
var fps_enabled: bool = false
var displayed_round: int = -1
var displayed_clock_second: int = -1
var displayed_roll_second: int = -2
var displayed_end_second: int = -2
var last_clock_color: Color = Color.TRANSPARENT

func setup(source: Node) -> void:
	game = source
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.night()
	roll = make_button("Tung xúc xắc", Vector2(0.5, 1.0), Vector2(290, 58))
	_style_roll_button()
	roll.pressed.connect(game.roll_dice)
	end = make_button("Kết thúc lượt", Vector2(0.5, 1.0), Vector2(290, 58))
	UI.night_action(end)
	end.pressed.connect(game.turn_manager.end_turn)
	roll.hide()
	end.hide()

	var top := CenterContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 14
	top.offset_bottom = 64
	top_bar = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 8)
	top.add_child(top_bar)
	var round_box := _chip(top_bar)
	round_label = _chip_label(round_box, "Vòng 1", UI.NIGHT_MUTED)
	clock_box = _chip(top_bar)
	clock = _chip_label(clock_box, "00:00", UI.NIGHT_TEXT)
	clock.custom_minimum_size.x = 58
	clock_box.hide()
	menu = Button.new()
	menu.text = "Menu"
	menu.custom_minimum_size = Vector2(72, 44)
	menu.tooltip_text = "Menu trận (Esc)"
	menu.pressed.connect(game._toggle_pause_menu)
	top_bar.add_child(menu)
	chat = Button.new()
	chat.text = "Chat"
	chat.custom_minimum_size = Vector2(62, 44)
	chat.tooltip_text = "Chat phòng Online"
	chat.pressed.connect(_open_chat)
	chat.hide()
	top_bar.add_child(chat)
	NetworkManager.social_changed.connect(_on_social_changed)
	get_viewport().size_changed.connect(_layout_bottom)
	_layout_bottom()
	dice_view = Control.new()
	add_child(dice_view)
	place(dice_view, Vector2(0.5, 0.36), Vector2(280, 150))
	dice_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_view.draw.connect(draw_dice)
	dice_view.hide()
	fps_label = make_label(Vector2(0.5, 0.0), Vector2(150, 26), 16)
	fps_label.offset_top = 66
	fps_label.offset_bottom = 92
	fps_label.hide()
	fps_enabled = bool(Engine.get_meta("ctp_show_fps", false))

func _open_chat() -> void:
	game._toggle_room_chat()
	chat_unread = 0
	chat.text = "Chat"

func _on_social_changed() -> void:
	var feed: Array = NetworkManager.social_messages
	if feed.is_empty():
		chat_unread = 0
		chat.text = "Chat"
		return
	if not NetworkManager.match_started or not NetworkManager.local_registered() or game.is_room_chat_open():
		return
	var row: Dictionary = feed.back()
	if int(row.get("peer_id", 0)) == multiplayer.get_unique_id():
		return
	chat_unread = mini(99, chat_unread + 1)
	chat.text = "Chat • %d" % chat_unread
	if int(row.get("kind", -1)) == 2 and is_instance_valid(game.gameplay_feedback) and not game.pause_menu.visible and not game.card_panel.visible and not game.property_panel.visible:
		game.gameplay_feedback.notice("%s • %s" % [str(row.get("name", "")), str(row.get("text", ""))], UI.NIGHT_MINT, 1.8)


func _style_roll_button() -> void:
	roll.icon = preload("res://assets/images/ui/roll_dice_mark.svg")
	roll.add_theme_constant_override("icon_max_width", 34)
	roll.add_theme_constant_override("h_separation", 10)
	var fills := {"normal": Color("#F4BA62"), "hover": Color("#FFD189"), "pressed": Color("#D59639")}
	for key in fills:
		var style := UI.night_panel(fills[key], 30, Color("#FFE2A4"), 8)
		style.set_border_width_all(2)
		style.content_margin_left = 20
		style.content_margin_right = 20
		style.shadow_color = Color(0.24, 0.10, 0.025, 0.48)
		style.shadow_size = 7 if key != "pressed" else 2
		style.shadow_offset = Vector2(0, 4)
		roll.add_theme_stylebox_override(key, style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		roll.add_theme_color_override(key, UI.NIGHT_INK)

func _chip(parent: Container) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size.y = 44
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 12, Color.TRANSPARENT, 8))
	parent.add_child(panel)
	return panel

func _chip_label(parent: Control, caption: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _layout_bottom() -> void:
	var view := get_viewport_rect().size
	var height := 52.0 if view.y < 720.0 else 58.0
	var width := clampf(view.x * 0.32, 242.0, 310.0)
	for b in [roll, end]:
		place(b, Vector2(0.5, 1.0), Vector2(width, height))
		b.offset_top = -80.0 - height
		b.offset_bottom = -80.0

func place(c: Control, anchor: Vector2, extent: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = -extent.x / 2.0
	c.offset_right = extent.x / 2.0
	c.offset_top = -extent.y / 2.0
	c.offset_bottom = extent.y / 2.0

func make_button(caption: String, anchor: Vector2, extent: Vector2) -> Button:
	var b := Button.new()
	b.text = caption
	add_child(b)
	place(b, anchor, extent)
	b.add_theme_font_size_override("font_size", 24)
	return b

func make_label(anchor: Vector2, extent: Vector2, font_size: int) -> Label:
	var l := Label.new()
	add_child(l)
	place(l, anchor, extent)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("#14252e"))
	l.add_theme_constant_override("outline_size", 8)
	return l

func _process(_delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(roll):
		return
	fps_elapsed += _delta
	if fps_elapsed >= 0.5:
		fps_elapsed = 0.0
		fps_enabled = bool(Engine.get_meta("ctp_show_fps", false))
		fps_label.visible = fps_enabled
		if fps_enabled:
			fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	var turns = game.turn_manager
	var blocked: bool = game.is_opening_draw() or game.pause_menu.visible or game.game_over_panel.visible or game.property_panel.visible or game.upgrade_panel.visible or game.building_panel.visible or game.card_panel.visible or game.jail_panel.visible or game.property_target_panel.visible
	var finished: bool = turns.current_state == TurnManager.TurnState.GAME_OVER
	var chat_available := NetworkManager.match_started and NetworkManager.local_registered() and not NetworkManager.recovery_blocks_gameplay()
	if game.is_room_chat_open() and (blocked or finished or not chat_available):
		game._close_room_chat()
	var chat_open: bool = game.is_room_chat_open()
	chat.visible = chat_available
	blocked = blocked or chat_open
	var bot_turn: bool = game.is_offline_bot_turn()
	roll.visible = not bot_turn and not blocked and not finished and not showing_dice and not game.roll_button.disabled and turns.can_roll()
	if roll.visible:
		var action_ms: int = game.auto_action_remaining_ms()
		var action_second := ceili(action_ms / 1000.0) if action_ms >= 0 else -1
		if action_second != displayed_roll_second:
			displayed_roll_second = action_second
			roll.text = "Tung xúc xắc (%ds)" % action_second if action_second >= 0 else "Tung xúc xắc"
	end.visible = not roll.visible and not bot_turn and not blocked and not finished and not showing_dice and turns.can_end_turn()
	if end.visible:
		var remaining_ms: int = game.auto_end_remaining_ms()
		var end_second := ceili(remaining_ms / 1000.0) if remaining_ms >= 0 else -1
		if end_second != displayed_end_second:
			displayed_end_second = end_second
			end.text = "Kết thúc lượt (%ds)" % end_second if end_second >= 0 else "Kết thúc lượt"
		end.disabled = remaining_ms == 0

	top_bar.visible = not finished and not blocked
	clock_box.visible = not finished and turns.game_mode == TurnManager.GameMode.TIMED
	if top_bar.visible:
		if turns.round_number != displayed_round:
			displayed_round = turns.round_number
			round_label.text = "Vòng %d" % displayed_round
		if clock_box.visible:
			var remaining: int = 0 if turns.time_expired else maxi(0, ceili(turns.time_limit_minutes * 60 - turns.elapsed_seconds))
			if remaining != displayed_clock_second:
				displayed_clock_second = remaining
				clock.text = "%02d:%02d" % [int(remaining / 60.0), remaining % 60]
				var clock_color := UI.NIGHT_DANGER if remaining < 60 else (Color("#FFD995") if remaining < 300 else UI.NIGHT_TEXT)
				if clock_color != last_clock_color:
					last_clock_color = clock_color
					clock.add_theme_color_override("font_color", clock_color)

	dice_view.visible = showing_dice and not blocked and not finished

func animate_dice(a: int, b: int, duration: float) -> void:
	if dice_animation != null and dice_animation.is_valid():
		dice_animation.kill()
	showing_dice = true
	dice_total = 0
	dice_animation = create_tween()
	for i in range(8):
		dice_animation.tween_callback(dice_frame.bind(i))
		dice_animation.tween_interval(duration * 0.95 / 8.0)
	dice_animation.tween_callback(dice_result.bind(a, b))
	dice_animation.tween_interval(duration * 0.2 + 0.6)
	dice_animation.tween_callback(func(): showing_dice = false)

func dice_frame(i: int) -> void:
	dice_values = [1 + posmod(i * 5 + 2, 6), 1 + posmod(i * 3 + 1, 6)]
	dice_angle = sin(float(i) * 1.8) * 0.32
	dice_view.queue_redraw()

func dice_result(a: int, b: int) -> void:
	dice_values = [a, b]
	dice_total = a + b
	dice_angle = 0.0
	dice_view.queue_redraw()

func draw_dice() -> void:
	var pip_map: Array = [[], [Vector2.ZERO], [Vector2(-1,-1),Vector2(1,1)], [Vector2(-1,-1),Vector2.ZERO,Vector2(1,1)], [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)], [Vector2(-1,-1),Vector2(1,-1),Vector2.ZERO,Vector2(-1,1),Vector2(1,1)], [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,0),Vector2(1,0),Vector2(-1,1),Vector2(1,1)]]
	for i in range(2):
		dice_view.draw_set_transform(Vector2(76 + i * 128, 88), dice_angle * (1 if i == 0 else -1))
		dice_view.draw_colored_polygon(PackedVector2Array([Vector2(-40,-25),Vector2(0,-47),Vector2(40,-25),Vector2(0,-3)]), Color("#fff0d2"))
		dice_view.draw_colored_polygon(PackedVector2Array([Vector2(-40,-25),Vector2(0,-3),Vector2(0,42),Vector2(-40,20)]), Color("#dfbc8b"))
		dice_view.draw_colored_polygon(PackedVector2Array([Vector2(0,-3),Vector2(40,-25),Vector2(40,20),Vector2(0,42)]), Color("#b88a58"))
		for pip in pip_map[dice_values[i]]:
			dice_view.draw_circle(Vector2((pip.x-pip.y)*11, -25+(pip.x+pip.y)*6), 3.8, Color("#4a2e1b"))
	dice_view.draw_set_transform(Vector2.ZERO)
	if dice_total > 0:
		dice_view.draw_rect(Rect2(112, 0, 56, 38), Color("#20352e"))
		dice_view.draw_string(ThemeDB.fallback_font, Vector2(112, 29), str(dice_total), HORIZONTAL_ALIGNMENT_CENTER, 56, 28, Color.WHITE)
