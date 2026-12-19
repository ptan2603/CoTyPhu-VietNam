extends "res://release_docs/ban_co_40.gd"

# F6 only. All examples are generated from the same catalog as real games.
const Catalog41 = preload("res://scripts/pho_hoi/catalog.gd")
const LAYOUT := Vector2(1440,752)
var showroom: CanvasLayer
var frame: Panel
var title: Label
var choices: Array[Button] = []
var pieces: Array[Node3D] = []
var stage: SubViewport
var hero := 0
var shade := 0
var yaw := -0.45
var on_board := false

func _ready() -> void:
	super._ready()
	for n in 2:
		var btn := actions[0].duplicate(0) as Button
		btn.text = ["7   Cọc đất","8   Đủ cấp"][n]
		btn.custom_minimum_size.x = 124
		btn.button_group = actions[0].button_group
		btn.pressed.connect(present.bind(5+n))
		bar.add_child(btn)
		bar.move_child(btn,6+n)
		actions.append(btn)
	var toggle := Button.new()
	toggle.text = "Tab   Xem 3D"
	toggle.pressed.connect(_toggle)
	bar.add_child(toggle)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_MINSIZE,7)
	_build_showroom()
	_fit()
	show_set(0)
	present(6)
	bar.hide()

func _fit() -> void:
	super._fit()
	if not is_instance_valid(frame): return
	var screen := get_viewport().get_visible_rect().size
	var zoom := minf((screen.x-32.0)/LAYOUT.x,(screen.y-24.0)/LAYOUT.y)
	frame.scale = Vector2.ONE * zoom
	frame.position = (screen - LAYOUT * zoom) * 0.5

func _caption(value: String, pos: Vector2, width: float, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = pos
	label.size = Vector2(width,52)
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",color)
	frame.add_child(label)
	return label

func _button(value: String, x: float, y: float, width: float, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = value
	btn.position = Vector2(x,y)
	btn.size = Vector2(width,58)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(action)
	frame.add_child(btn)
	return btn

func _build_showroom() -> void:
	showroom = CanvasLayer.new()
	showroom.layer = 80
	add_child(showroom)
	var bg := ColorRect.new()
	bg.color = Color("#081725")
	showroom.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = Panel.new()
	frame.theme = UI.night()
	frame.size = LAYOUT
	frame.add_theme_stylebox_override("panel",UI.night_panel(Color("#102835"),28,Color("#416674"),0))
	showroom.add_child(frame)
	_caption("PHỐ HỘI    /    v4.5.0",Vector2(28,25),268,23,UI.GOLD)
	title = _caption("",Vector2(298,19),844,36,UI.NIGHT_TEXT)
	UI.night_action(_button("Tab   Xem bàn cờ",1168,22,244,_toggle))
	var x := 29
	var widths := [122,126,104,147,196,144,107,222,148]
	for i in 9:
		var btn := _button("%d  %s" % [i+1,Catalog41.NAMES[i] if i<8 else "Phố Hội"],x,102,widths[i],show_set.bind(i))
		btn.add_theme_font_size_override("font_size",17)
		x += widths[i]+8
		btn.toggle_mode = true
		btn.add_theme_stylebox_override("pressed",UI.night_panel(Color("#28544F"),12,UI.NIGHT_MINT,8))
		btn.add_theme_color_override("font_pressed_color",UI.GOLD)
		choices.append(btn)
	for i in 5:
		var box := Panel.new()
		box.position = Vector2(35+i*275,188)
		box.size = Vector2(268,430)
		box.add_theme_stylebox_override("panel",UI.night_panel(Color("#183744"),19,Color("#2D505B"),0))
		frame.add_child(box)
		_caption("Cọc đất" if i==0 else Catalog41.STAGES[i],Vector2(box.position.x,550),268,24,UI.GOLD)
	stage = SubViewport.new()
	stage.size = Vector2i(2062,558)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.gui_disable_input = true
	stage.msaa_3d = Viewport.MSAA_2X
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(stage)
	var img := TextureRect.new()
	img.texture = stage.get_texture()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.position = Vector2(31,182)
	img.size = Vector2(1375,372)
	img.mouse_default_cursor_shape = Control.CURSOR_DRAG
	img.gui_input.connect(_drag)
	frame.add_child(img)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 19.5
	cam.position = Vector3(0,6.35,11)
	cam.look_at(Vector3(0,1.79,0))
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E3EFFF")
	env.ambient_light_energy = 0.65
	cam.environment = env
	for pos in [Vector3(-3,6,4),Vector3(4,2,3),Vector3(2,4,-4)]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.position = pos
		light.look_at(Vector3.ZERO)
		light.light_energy = 0.88 if pos.x < 0 else 0.42
		light.light_color = Color("#FFEDD1") if pos.x<0 else Color("#D8EBFF")
	_caption("Kéo chuột để xoay cả bộ    ·    F8  Dừng",Vector2(22,660),537,20,UI.NIGHT_MUTED)
	_button("R   Đặt lại",598,655,217,_turn.bind(-0.45))
	_button("C   Đổi màu người chơi",829,655,350,_color)
	_button("Xem bàn cờ",1192,655,215,_toggle)

func _drag(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_turn(yaw + event.relative.x*0.012)

func _turn(angle: float) -> void:
	yaw = angle
	for prop in pieces: prop.rotation.y = yaw
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func _color() -> void:
	shade = (shade+1) % NetworkManager.TOKEN_COLORS.size()
	show_set(hero)

func show_set(id: int) -> void:
	hero = id
	title.text = Catalog41.ESTATE_NAMES[id] if id<8 else "Kiến trúc Phố Hội"
	for i in choices.size(): choices[i].set_pressed_no_signal(i==id)
	for piece in pieces:
		stage.remove_child(piece)
		piece.queue_free()
	pieces.clear()
	for i in 5:
		var model := Catalog41.estate(id,i,NetworkManager.TOKEN_COLORS[shade])
		model.position.x = (i-2)*3.90
		stage.add_child(model)
		pieces.append(model)
	_turn(yaw)

func _toggle() -> void:
	on_board = not on_board
	showroom.visible = not on_board
	bar.visible = on_board
	if on_board:
		# The four gallery seats use the selected collection and its neighbours.
		# Do not touch actual saved player preferences.
		for j in game.player_manager.players.size():
			var person = game.player_manager.players[j]
			var token = game.player_manager.tokens[j]
			person.classic_estate = hero==8
			person.character_id = (hero+j)%8
			token.actor.change_preview(person.character_id,person.player_color)
		present(6)
		_fit()
	else:
		_turn(yaw)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			_toggle()
		elif on_board:
			if event.keycode in [KEY_7,KEY_8]: present(event.keycode-KEY_7+5)
			else: return
		elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
			show_set(event.keycode-KEY_1)
		elif event.keycode == KEY_C: _color()
		elif event.keycode == KEY_R: _turn(-0.45)
		else: return
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if on_board: super._unhandled_key_input(event)

func present(mode: int) -> void:
	if mode<5:
		super.present(mode)
		return
	super.present(0)
	actions[0].set_pressed_no_signal(false)
	actions[mode].set_pressed_no_signal(true)
	var slot := 0
	for id in 40:
		if BoardDataManager.get_tile(id).type != "property": continue
		var seat := mini(3,floori(slot/5.0))
		game.property_manager.property_owners[id] = seat
		game.player_manager.get_player(seat).add_property(id)
		game.building_manager.building_levels[id] = 0 if mode==5 else slot%5
		game.building_manager.update_building_model(id,false)
		game.property_effects._refresh(id)
		slot += 1
	game.gameplay_feedback.sync_color_groups()
