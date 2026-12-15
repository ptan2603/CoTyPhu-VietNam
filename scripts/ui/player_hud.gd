extends Control

var game: Node
var roll: Button
var end: Button
var clock: Label
var clock_frame: TextureRect
var status: Label
var dice_view: Control
var dice_values: Array[int] = [1, 1]
var dice_angle: float = 0.0
var dice_total: int = 0
var dice_animation: Tween
var showing_dice: bool = false
var fps_label: Label
var fps_elapsed: float = 1.0
var fps_enabled: bool = false
var last_clock_font: int = -1
var last_clock_color: Color = Color.TRANSPARENT

func setup(source: Node) -> void:
	game = source
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = preload("res://scripts/ui/branding.gd").build_theme()
	roll = make_button("TUNG XÚC XẮC", Vector2(0.5, 0.72), Vector2(370, 78))
	roll.pressed.connect(game.roll_dice)
	end = make_button("KẾT THÚC LƯỢT", Vector2(0.5, 0.72), Vector2(370, 78))
	end.pressed.connect(game.turn_manager.end_turn)
	var menu := make_button("⚙", Vector2(0.5, 0.045), Vector2(56, 48))
	menu.tooltip_text = "Menu (ESC)"
	menu.pressed.connect(game._toggle_pause_menu)
	clock_frame = TextureRect.new()
	clock_frame.texture = preload("res://assets/images/board/center/clock_frame.svg")
	clock_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clock_frame.stretch_mode = TextureRect.STRETCH_SCALE
	clock_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clock_frame)
	clock = Label.new()
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.add_theme_font_size_override("font_size", 27)
	clock_frame.add_child(clock)
	clock_frame.hide()
	status = make_label(Vector2(0.5, 0.92), Vector2(850, 64), 23)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dice_view = Control.new()
	add_child(dice_view)
	place(dice_view, Vector2(0.5, 0.36), Vector2(280, 150))
	dice_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_view.draw.connect(draw_dice)
	dice_view.hide()
	fps_label = make_label(Vector2(0.5, 0.09), Vector2(180, 28), 16)
	fps_label.hide()
	fps_enabled = bool(Engine.get_meta("ctp_show_fps", false))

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
	b.add_theme_font_size_override("font_size", 27)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#138ec2") if state == "normal" else Color("#0876a6")
		style.border_color = Color("#d9f5ff")
		style.set_border_width_all(2)
		style.set_corner_radius_all(14)
		b.add_theme_stylebox_override(state, style)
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
	var blocked: bool = game.pause_menu.visible or game.game_over_panel.visible or game.property_panel.visible or game.upgrade_panel.visible or game.building_panel.visible or game.card_panel.visible or game.jail_panel.visible or game.property_target_panel.visible
	var finished: bool = turns.current_state == TurnManager.TurnState.GAME_OVER
	roll.visible = not blocked and not finished and not showing_dice and not game.roll_button.disabled and turns.can_roll()
	var action_ms: int = game.auto_action_remaining_ms()
	roll.text = "TUNG XÚC XẮC (%ds)" % ceili(action_ms / 1000.0) if action_ms >= 0 else "TUNG XÚC XẮC"
	end.visible = not blocked and not finished and not showing_dice and turns.can_end_turn()
	var remaining_ms: int = game.auto_end_remaining_ms()
	end.text = "KẾT THÚC LƯỢT (%ds)" % ceili(remaining_ms / 1000.0) if remaining_ms >= 0 else "KẾT THÚC LƯỢT"
	end.disabled = remaining_ms == 0

	clock_frame.visible = not finished and turns.game_mode == TurnManager.GameMode.TIMED
	var camera := get_viewport().get_camera_3d()
	if camera != null and clock_frame.visible:
		var world: Vector3 = game.board.to_global(Vector3(3.05, 0.04, -3.05))
		var point: Vector2 = camera.unproject_position(world)
		var factor: float = get_viewport_rect().size.y / 1080.0 * 0.95
		clock_frame.size = Vector2(240, 100) * factor
		clock_frame.position = point - Vector2(clock_frame.size.x * 0.5, clock_frame.size.y * 0.958)
		clock.position = Vector2(12, 5) * factor
		clock.size = Vector2(216, 66) * factor
		var font_size := maxi(14, roundi(34 * factor))
		if font_size != last_clock_font:
			last_clock_font = font_size
			clock.add_theme_font_size_override("font_size", font_size)
	var remaining: int = maxi(0, ceili(turns.time_limit_minutes * 60 - turns.elapsed_seconds))
	clock.text = "%02d:%02d" % [int(remaining / 60.0), remaining % 60]
	if turns.time_expired:
		clock.text = "00:00"
	var clock_color := Color("#ff7770") if remaining < 60 else (Color("#ffe08a") if remaining < 300 else Color.WHITE)
	if clock_color != last_clock_color:
		last_clock_color = clock_color
		clock.add_theme_color_override("font_color", clock_color)
	status.visible = not blocked and not finished
	status.text = turns.status_message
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
		dice_view.draw_colored_polygon(PackedVector2Array([Vector2(-40,-25),Vector2(0,-47),Vector2(40,-25),Vector2(0,-3)]), Color("#f2faff"))
		dice_view.draw_colored_polygon(PackedVector2Array([Vector2(-40,-25),Vector2(0,-3),Vector2(0,42),Vector2(-40,20)]), Color("#cbd9f2"))
		dice_view.draw_colored_polygon(PackedVector2Array([Vector2(0,-3),Vector2(40,-25),Vector2(40,20),Vector2(0,42)]), Color("#91b6df"))
		for pip in pip_map[dice_values[i]]:
			dice_view.draw_circle(Vector2((pip.x-pip.y)*11, -25+(pip.x+pip.y)*6), 3.8, Color("#31466a"))
	dice_view.draw_set_transform(Vector2.ZERO)
	if dice_total > 0:
		dice_view.draw_rect(Rect2(112, 0, 56, 38), Color("#20352e"))
		dice_view.draw_string(ThemeDB.fallback_font, Vector2(112, 29), str(dice_total), HORIZONTAL_ALIGNMENT_CENTER, 56, 28, Color.WHITE)
