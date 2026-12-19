extends CanvasLayer

const UI = preload("res://scripts/ui/ui_theme.gd")
const Actor = preload("res://scripts/pho_hoi/actor.gd")
const Catalog = preload("res://scripts/pho_hoi/catalog.gd")
const SIZE := Vector2(1120, 664)

signal confirmed(seats: Array[int])

var online := false
var humans := 1
var seat := 0
var seats: Array[int] = []
var selected := 0
var palette := 0
var panel := Panel.new()
var tiles: Array[Button] = []
var actor: Actor
var world := SubViewport.new()
var heading: Label
var caption: Label
var hint: Label
var accept: Button
var mark: Panel
var dragging := false
var previous_focus: Control
var waiting := -1
var yaw := -0.22

func open_offline(parent: Node, requested: Array, total: int, people: int) -> void:
	humans = people
	seats = Catalog.assign_seats(requested.slice(0, people), total)
	parent.add_child(self)
	_preview(seats[0])

func open_online(parent: Node) -> void:
	online = true
	parent.add_child(self)
	NetworkManager.players_changed.connect(_roster)
	NetworkManager.connection_changed.connect(_roster)
	NetworkManager.match_config_changed.connect(_roster)
	_roster()

func _ready() -> void:
	layer = 60
	previous_focus = get_viewport().gui_get_focus_owner()
	if is_instance_valid(previous_focus):
		previous_focus.release_focus()
	var screen := ColorRect.new()
	screen.color = Color("#061019df")
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(panel)
	panel.size = SIZE
	panel.theme = UI.night()
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_SURFACE, 26, Color("#48616D"), 0))
	screen.resized.connect(_fit)
	_fit()
	_label("PHỐ HỘI    /    CHỌN NHÂN VẬT", 36, 25, 720, 25, UI.GOLD)
	_button("Đóng", 967, 20, 121, 47, _close)
	var backdrop := Panel.new()
	panel.add_child(backdrop)
	backdrop.position = Vector2(28, 90)
	backdrop.size = Vector2(400, 540)
	backdrop.add_theme_stylebox_override("panel", UI.night_panel(Color("#0D2935"), 22, Color("#30535D"), 0))
	caption = _label("", 44, 107, 368, 19, UI.NIGHT_MINT, true)
	_make_stage()
	heading = _label("", 40, 531, 376, 26, UI.NIGHT_TEXT, true)
	_label("Kéo để xoay  •  Nhấn mẫu để chào", 38, 582, 380, 16, UI.NIGHT_MUTED, true)
	for i in Catalog.NAMES.size():
		var x := 456 + i % 4 * 161
		var y := 88 + (i >> 2) * 199
		var tile := _button("", x, y, 149, 188, _preview.bind(i))
		tile.add_theme_stylebox_override("hover", UI.night_panel(Color("#38545D"), 15, UI.GOLD, 0))
		tile.add_theme_stylebox_override("disabled", UI.night_panel(Color("#111D29"), 15, Color.TRANSPARENT, 0))
		var icon := Catalog.portrait(i, 135)
		tile.add_child(icon)
		icon.position = Vector2(7, 5)
		var title := _label(Catalog.NAMES[i], 0, 0, 149, 15, UI.NIGHT_TEXT, true)
		title.reparent(tile, false)
		title.position = Vector2(0, 142)
		title.size = Vector2(149, 33)
		tiles.append(tile)
	hint = _label("", 458, 495, 632, 17, UI.NIGHT_MUTED)
	if not online and humans > 1:
		_button("‹  Ghế trước", 455, 562, 146, 58, _seat.bind(-1))
		_button("Ghế sau  ›", 610, 562, 142, 58, _seat.bind(1))
	else:
		_button("Vẫy tay", 455, 562, 146, 58, func(): actor.gesture())
		_button("Ăn mừng", 610, 562, 142, 58, func(): actor.gesture(true))
	accept = _button("Chọn nhân vật" if online else "Xác nhận cả nhóm", 769, 562, 319, 58, _confirm)
	UI.night_action(accept)
	accept.grab_focus()

func _fit() -> void:
	var rect := get_viewport().get_visible_rect().size
	var zoom := minf(rect.x / (SIZE.x + 40), rect.y / (SIZE.y + 40))
	panel.scale = Vector2.ONE * minf(1.35, zoom)
	panel.position = (rect - SIZE * panel.scale) * 0.5

func _label(message: String, x: int, y: int, width: int, font: int, tint: Color, centered: bool = false) -> Label:
	var label := Label.new()
	panel.add_child(label)
	label.position = Vector2(x, y)
	label.size = Vector2(width, 40)
	label.text = message
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_color_override("font_color", tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(title: String, x: int, y: int, w: int, h: int, action: Callable) -> Button:
	var btn := Button.new()
	panel.add_child(btn)
	btn.position = Vector2(x, y)
	btn.size = Vector2(w, h)
	btn.text = title
	btn.add_theme_font_size_override("font_size", 18)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(action)
	return btn

func _make_stage() -> void:
	var view := TextureRect.new()
	panel.add_child(view)
	view.position = Vector2(38, 149)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.size = Vector2(380, 380)
	view.mouse_default_cursor_shape = Control.CURSOR_DRAG
	view.gui_input.connect(_spin)
	world.size = Vector2i(600, 600)
	world.own_world_3d = true
	world.transparent_bg = true
	world.gui_disable_input = true
	world.msaa_3d = Viewport.MSAA_2X
	add_child(world)
	view.texture = world.get_texture()
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.38
	cam.position = Vector3(0, 3.2, 9)
	cam.look_at(Vector3(0, 1.29, 0))
	cam.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E5F2FF")
	env.ambient_light_energy = 0.65
	cam.environment = env
	for pos in [Vector3(-3, 5, 4), Vector3(3, 4, -3), Vector3(4, 2, 3)]:
		var light := DirectionalLight3D.new()
		world.add_child(light)
		light.position = pos
		light.look_at(Vector3.ZERO)
		light.light_energy = 0.45 if pos.y < 3 else 0.96
		light.light_color = Color("#FFE7CB") if pos.y > 3 else Color("#BCDFFF")
	var platform := Node3D.new()
	world.add_child(platform)
	var shapes = preload("res://scripts/board/board_visuals.gd")
	shapes.cylinder(platform, 1.02, 1.02, 0.13, Vector3(0,-0.07,0), Color("#1E4252"), 64)
	shapes.cylinder(platform, 1.03, 1.03, 0.02, Vector3(0,-0.07,0), UI.GOLD, 64)
	mark = Panel.new()
	panel.add_child(mark)
	mark.position = Vector2(130, 526)
	mark.size = Vector2(196, 4)

func _spin(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			actor.gesture()
	elif event is InputEventMouseMotion and dragging:
		yaw += event.relative.x * 0.012
		actor.rotation.y = yaw

func _taken(index: int) -> bool:
	if online:
		return NetworkManager.character_taken(index, multiplayer.get_unique_id())
	var other := seats.find(index)
	return other >= 0 and other < humans and other != seat

func _seat(direction: int) -> void:
	seat = posmod(seat + direction, humans)
	palette = seat
	_preview(seats[seat])

func _preview(index: int) -> void:
	if waiting >= 0 or _taken(index):
		return
	selected = index
	if not online:
		seats[seat] = index
		seats = Catalog.assign_seats(seats.slice(0, humans), seats.size())
	var color: Color = NetworkManager.TOKEN_COLORS[palette]
	if is_instance_valid(actor):
		actor.hide()
		actor.queue_free()
	actor = Actor.new()
	world.add_child(actor)
	actor.setup(index, color, false)
	actor.rotation.y = yaw
	actor.gesture(false, 1.1)
	heading.text = Catalog.NAMES[index]
	mark.add_theme_stylebox_override("panel", UI.night_panel(color, 2, Color.TRANSPARENT, 0))
	caption.text = ("Bạn" if online else "Ghế %d / %d" % [seat + 1, humans]) + "   •   " + NetworkManager.TOKEN_COLOR_NAMES[palette]
	caption.add_theme_color_override("font_color", color.lightened(0.35))
	hint.text = "Đổi nhân vật sẽ hủy trạng thái sẵn sàng của bạn." if online and not NetworkManager.is_host else "Mỗi người chọn một nhân vật riêng."
	if not online and seats.size() > humans:
		hint.text = "%d ghế người chơi  •  %d máy tự chọn nhân vật còn trống" % [humans, seats.size() - humans]
	for i in tiles.size():
		var tile := tiles[i]
		tile.disabled = _taken(i)
		tile.modulate = Color("#ffffff62") if tile.disabled else Color.WHITE
		tile.tooltip_text = "Đã có người chọn" if tile.disabled else Catalog.NAMES[i]
		tile.add_theme_stylebox_override("normal", UI.night_panel(Color("#32494D") if i == selected else UI.NIGHT_RAISED, 15, UI.GOLD if i == selected else Color("#37515C"), 0))

func _confirm() -> void:
	if not online:
		confirmed.emit(seats.duplicate())
		_close()
		return
	if not NetworkManager.local_registered() or NetworkManager.lobby_config_locked or NetworkManager.match_started:
		_close()
		return
	if int(NetworkManager.players[multiplayer.get_unique_id()].get("character_id", -1)) == selected:
		_close()
		return
	waiting = selected
	accept.disabled = true
	hint.text = "Đang chờ chủ phòng xác nhận…"
	NetworkManager.select_character(selected)

func _roster() -> void:
	if not NetworkManager.local_registered() or NetworkManager.lobby_config_locked or NetworkManager.match_started:
		_close()
		return
	var info: Dictionary = NetworkManager.players[multiplayer.get_unique_id()]
	var mine := int(info.get("character_id", 0))
	palette = int(info.get("color_index", 0))
	if waiting == mine:
		_close()
		return
	var busy := _taken(selected)
	if waiting >= 0 and not busy:
		return
	waiting = -1
	accept.disabled = false
	if not is_instance_valid(actor):
		_preview(mine)
	else:
		_preview(mine if busy else selected)
		if busy:
			hint.text = "Nhân vật này vừa được chọn. Bạn hãy chọn mẫu còn trống."

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	hide()
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	queue_free()
