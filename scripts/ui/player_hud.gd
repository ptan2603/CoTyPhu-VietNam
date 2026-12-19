extends Control
const Rules = preload("res://scripts/core/match_rules.gd")

const UI = preload("res://scripts/ui/ui_theme.gd")

var game: Node
var roll: Button
var end: Button
var clock: Label
var clock_box: PanelContainer
var top_bar: HBoxContainer
var menu: Button
var chat: Button
var reactions := preload("res://scripts/ui/table_social.gd").new()
var chat_unread: int = 0
var round_label: Label
const Dice = preload("res://scripts/ui/dice_stage.gd")
var dice_view: Dice
var dice_pending := false
signal dice_resolved
var dice_values: Array[int] = [1, 1]
const Ring = preload("res://scripts/ui/action_ring.gd")
var roll_ring: Ring
var end_ring: Ring
var header: CenterContainer
var history: Button
var waiting: Label
var dice_total: int = 0
var dice_animation: Tween
var showing_dice: bool = false
var fps_label: Label
var fps_elapsed: float = 1.0
var fps_enabled: bool = false
var displayed_round: int = -1
var displayed_clock_second: int = -1
var last_clock_color: Color = Color.TRANSPARENT

func setup(source: Node) -> void:
	game = source
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.night()
	roll = make_button("Tung xúc xắc", Vector2(0.5, 1.0), Vector2(342, 64))
	_style_roll_button()
	roll.pressed.connect(game.roll_dice)
	end = make_button("Kết thúc lượt", Vector2(0.5, 1.0), Vector2(342, 64))
	UI.night_action(end)
	end.pressed.connect(game.turn_manager.end_turn)
	roll.hide()
	end.hide()

	roll_ring = _add_ring(roll)
	end_ring = _add_ring(end)
	header = CenterContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)
	place(header,Vector2(0.5,0),Vector2(860,54))
	header.offset_top = 0
	header.offset_bottom = 54
	header.pivot_offset = Vector2(430,0)
	top_bar = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 8)
	header.add_child(top_bar)
	var round_box := _chip(top_bar)
	round_label = _chip_label(round_box, "Vòng 1", UI.GOLD)
	clock_box = _chip(top_bar)
	clock = _chip_label(clock_box, "00:00", UI.NIGHT_TEXT)
	clock.custom_minimum_size.x = 76
	clock_box.hide()
	fps_label = _chip_label(top_bar,"",UI.NIGHT_MUTED)
	fps_label.add_theme_font_size_override("font_size",17)
	fps_label.custom_minimum_size.x = 78
	fps_label.hide()
	fps_enabled = bool(Engine.get_meta("ctp_show_fps", false))
	history = _tool("Nhật ký","Xem sự kiện gần đây. Thời gian vẫn chạy.","M4 4h16v16H4z M8 9h8 M8 13h8 M8 17h4")
	history.pressed.connect(func(): game.gameplay_feedback.feed.toggle())
	chat = _tool("Chat","Chat phòng Online","M3 4h18v13H10l-6 4v-4H3z M7 9h10 M7 13h6")
	chat.pressed.connect(_open_chat)
	chat.hide()
	menu = _tool("Menu","Menu trận (Esc)","M3 5h18 M3 12h18 M3 19h18")
	menu.pressed.connect(game._toggle_pause_menu)
	reactions.attach(self,game)
	NetworkManager.social_changed.connect(_on_social_changed)
	waiting = _chip_label(self,"",UI.NIGHT_TEXT)
	waiting.add_theme_font_size_override("font_size",23)
	waiting.add_theme_stylebox_override("normal",UI.night_panel(UI.NIGHT_BG,24,UI.NIGHT_LINE,6))
	waiting.clip_text = true
	waiting.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	waiting.hide()
	dice_view = Dice.new()
	add_child(dice_view)
	place(dice_view, Vector2(0.5, 0.47), Dice.EXTENT)
	dice_view.pivot_offset = Dice.EXTENT*0.5
	dice_view.skip_requested.connect(skip_dice)
	dice_view.hide()
	get_viewport().size_changed.connect(_layout_bottom)
	_layout_bottom()

func _tool(caption: String,hint: String,path: String) -> Button:
	var b := Button.new()
	b.text = caption
	b.tooltip_text = hint
	b.custom_minimum_size = Vector2(102,50)
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="none" stroke="#F9D58F" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" d="%s"/></svg>' % path
	if img.load_svg_from_string(svg,2.0) == OK:
		b.icon = ImageTexture.create_from_image(img)
		b.add_theme_constant_override("icon_max_width",23)
		b.add_theme_constant_override("h_separation",8)
	b.add_theme_font_size_override("font_size",21)
	top_bar.add_child(b)
	return b

func _add_ring(b: Button) -> Ring:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",26)
	for key in ["normal","pressed","hover","disabled"]:
		var box := b.get_theme_stylebox(key).duplicate() as StyleBoxFlat
		if not box: continue
		box.set_corner_radius_all(31)
		box.content_margin_left = 28 if b == roll else 52
		box.content_margin_right = 14
		b.add_theme_stylebox_override(key,box)
	var circle := Ring.new()
	b.add_child(circle)
	circle.position = Vector2(281,8)
	return circle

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
	if not NetworkManager.match_started or not NetworkManager.local_registered():
		return
	var row: Dictionary = feed.back()
	reactions.receive(row)
	if game.is_room_chat_open() or int(row.get("peer_id", 0)) == multiplayer.get_unique_id():
		return
	chat_unread = mini(99, chat_unread + 1)
	chat.text = "Chat • %d" % chat_unread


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
	panel.custom_minimum_size.y = 50
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 13, Color("#49616B"), 9))
	parent.add_child(panel)
	return panel

func _chip_label(parent: Control, caption: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",22)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _layout_bottom() -> void:
	var view := get_viewport_rect().size
	var k := minf(view.y/930.0,view.x/1470.0)
	header.scale = Vector2.ONE*k
	header.offset_top = roundf(6*k)
	header.offset_bottom = header.offset_top+54
	dice_view.scale = Vector2.ONE*minf(view.y/920.0,view.x/1470.0)
	for b: Control in [roll, end, waiting]:
		var extent := Vector2(420,53) if b == waiting else Vector2(342,64)
		place(b, Vector2(0.5, 1.0), extent)
		b.pivot_offset = Vector2(extent.x/2,extent.y)
		b.offset_top = -10*k-extent.y
		b.offset_bottom = -10*k
		b.scale = Vector2.ONE*k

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
	blocked = blocked or chat_open or NetworkManager.recovery_blocks_gameplay()
	var bot_turn: bool = game.is_offline_bot_turn()
	roll.visible = not bot_turn and not blocked and not finished and not showing_dice and not game.roll_button.disabled and turns.can_roll()
	if roll.visible:
		var action_ms: int = game.auto_action_remaining_ms()
		roll_ring.update_time(action_ms,game.AUTO_ACTION_MS)
	end.visible = not roll.visible and not bot_turn and not blocked and not finished and not showing_dice and turns.can_end_turn()
	if end.visible:
		var remaining_ms: int = game.auto_end_remaining_ms()
		end_ring.update_time(remaining_ms,game.AUTO_END_MS)
		end.disabled = remaining_ms == 0
	waiting.visible = not (blocked or finished or showing_dice or roll.visible or end.visible) and (bot_turn or NetworkManager.match_started) and not game.is_moving and not game.player_manager.is_moving
	if waiting.visible:
		var active: PlayerData = game.player_manager.get_active_player()
		waiting.text = "Lượt của " + active.player_name if active else "Chờ đồng bộ"

	top_bar.visible = not finished and not blocked
	clock_box.visible = not finished and turns.game_mode == TurnManager.GameMode.TIMED
	if top_bar.visible:
		if turns.round_number != displayed_round:
			displayed_round = turns.round_number
			round_label.text = "Vòng %d" % displayed_round
			if Rules.mode in [Rules.Mode.ROUNDS,Rules.Mode.FAST]: round_label.text+="/%d"%Rules.active.rounds
			if Rules.mode==Rules.Mode.WEALTH: round_label.text+=" · $%d"%Rules.active.wealth
			if Rules.mode==Rules.Mode.DISTRICTS: round_label.text+=" · %d nhóm"%Rules.active.districts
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

func cancel_dice() -> void:
	if dice_animation and dice_animation.is_valid(): dice_animation.kill()
	dice_pending = false
	dice_total = 0
	_hide_dice()

func _hide_dice() -> void:
	showing_dice = false
	dice_view.hide()
	dice_view.stop()

func animate_dice(a: int, b: int, duration: float) -> void:
	cancel_dice()
	showing_dice = true
	dice_pending = true
	dice_view.start(a,b,-1,true,true)
	if dice_view.reduced or duration <= 0.0:
		_land(true)
		return
	dice_animation = create_tween()
	dice_animation.tween_method(dice_view.advance,0.0,1.0,duration)
	dice_animation.tween_callback(_land)

func skip_dice() -> void:
	if not dice_pending: return
	if dice_animation and dice_animation.is_valid(): dice_animation.kill()
	_land(true)

func _land(skipped := false) -> void:
	if not dice_pending: return
	dice_pending = false
	var a := dice_view.values.x
	var b := dice_view.values.y
	dice_values = [a, b]
	dice_total = a + b
	dice_view.finish(skipped)
	game.dice_label.text = "Kẹt xe · %d điểm"%a if b==0 else "Xúc xắc: %d + %d = %d" % [a,b,a+b]
	if is_instance_valid(game.gameplay_feedback):
		game.gameplay_feedback.feed.record(game.dice_label.text,UI.GOLD,0)
	var hold := 0.55 if skipped else 0.80
	if NetworkManager.match_started:
		hold = maxf(hold,game.DICE_ANIMATION_TIME + 0.25 - (0.0 if skipped else Dice.SECONDS[dice_view.mode]))
	dice_animation = create_tween()
	dice_animation.tween_interval(hold)
	dice_animation.tween_callback(_hide_dice)
	dice_resolved.emit()
