extends Panel
const City = preload("res://scripts/core/city_events.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
# Optional read-only board magnifier. It neither catches clicks nor changes the camera.
const UI = preload("res://scripts/ui/ui_theme.gd")
const Faces = preload("res://scripts/board/tile_faces.gd")
var game: Node
var heading: Label
var detail: Label
var mark: ColorRect
var last_id := -1
var elapsed := 0.0

func attach(parent: Node,source: Node) -> void:
	name = "TileReader"
	game = source
	parent.add_child(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",UI.night_panel(Color("#0E1E2DFC"),20,Color("#E9BE78"),0))
	set_anchors_preset(PRESET_CENTER)
	offset_left = -246
	offset_right = 246
	offset_top = -53
	offset_bottom = 53
	mark = ColorRect.new()
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mark)
	mark.position = Vector2(26,20)
	mark.size = Vector2(6,66)
	heading = _line(11,45,30,UI.NIGHT_TEXT)
	detail = _line(56,35,22,UI.GOLD)
	hide()

func _line(top: int,h: int,px: int,tint: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",px)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)
	l.position = Vector2(37,top)
	l.size = Vector2(436,h)
	return l

func _process(delta: float) -> void:
	if not Input.is_key_pressed(KEY_SHIFT) or not get_window().has_focus() or blocked():
		if visible: hide()
		last_id = -1
		return
	elapsed += delta
	if elapsed < 0.045 and last_id >= 0: return
	elapsed = 0
	last_id = hit(get_viewport().get_mouse_position())
	visible = last_id >= 0
	if visible: describe(last_id)

func blocked() -> bool:
	return game.is_opening_draw() or game.pause_menu.visible or game.game_over_panel.visible or game.is_room_chat_open() or game.player_hud.showing_dice or game.card_panel.visible or game.property_panel.visible or game.upgrade_panel.visible or game.building_panel.visible or game.jail_panel.visible or game.property_target_panel.visible or game.is_moving or game.player_manager.is_moving or NetworkManager.recovery_blocks_gameplay()

func hit(mouse: Vector2) -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return -1
	var board: Node3D = game.board
	var origin := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	if absf(ray.y) < 0.001: return -1
	var world: Vector3 = origin+ray*((board.global_position.y+board.TILE_HEIGHT-origin.y)/ray.y)
	var p := board.to_local(world)
	for i in board.tile_positions.size():
		var delta: Vector3 = p-board.tile_positions[i]
		var width: float = board.CORNER_SIZE if i%10 == 0 else board.TILE_WIDTH
		var vertical: bool = i%10 != 0 and i%20 < 10
		if absf(delta.x) <= 0.5*(board.TILE_DEPTH if vertical else width) and absf(delta.z) <= 0.5*(width if vertical else board.TILE_DEPTH):
			return i
	return -1

func describe(id: int) -> void:
	var data := BoardDataManager.get_tile(id)
	var kind := str(data.type)
	heading.text = "Xuất phát" if id == 0 else str(data.name)
	mark.color = Faces.LAND_GLAZE.get(str(data.get("group","")),Faces.GLAZE.get(kind,UI.GOLD))
	if game.property_manager.is_purchasable(id):
		if City.fairs.has(id): heading.text+=" · Hội chợ ×2,5"
		if City.prizes.has(id): heading.text+=" · "+("Xu $100" if City.kind==City.DRAGON else "Hộp quà")
		if City.closed.has(id): heading.text+=" · Siêu bão"
		heading.add_theme_font_size_override("font_size",21 if heading.text.length()>20 else 28)
		var owner: int = game.property_manager.get_owner_id(id)
		if owner < 0:
			detail.text = "Giá mua   $%d" % game.property_manager.get_price(id)
		else:
			var person: PlayerData = game.player_manager.get_player(owner)
			var who := person.player_name if person != null else ""
			var rent: int = game.property_manager.get_rent(id)
			detail.text = "Thuê  $%d   ·   %s" % [rent,who]
		return
	match kind:
		"start": detail.text = "Qua ô nhận $%d" % City.salary(game.player_manager.go_salary,game.player_manager.active_player_index)
		"tax": detail.text = "%d%% %s" % [int(data.tax_rate) if Rules.tax_enabled(data) else 0,"thu nhập" if data.tax_basis=="income" else "giá trị tài sản"]
		"chance","fortune": detail.text = "Rút thẻ " + str(data.name)
		"jail": detail.text = "Khu thăm tù và nhà tù"
		"go_to_jail": detail.text = "Di chuyển đến nhà tù"
		"festival": detail.text = "Tổ chức lễ hội trên đất của bạn" if Rules.active.festival else "Lễ hội đã tắt"
		_: detail.text = ""
