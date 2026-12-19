class_name BuildingPanel
extends Control

signal sale_requested(tile_ids: Array[int])
@onready var property_manager = $"../../PropertyManager"
@onready var building_manager = $"../../BuildingManager"
@onready var board: Node3D = $"../../Board"
var info: Label
var summary: Label
var sell: Button
var auto_button: Button
var panel: PanelContainer
var markers: Dictionary = {}
var _last_layout: Array = []
var choices: Dictionary = {}
var selected: Array[int] = []
var available: Array[int] = []
var pending: bool = false
var debtor: PlayerData
var debt: int

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.0)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	panel.custom_minimum_size.x = 440
	panel.minimum_size_changed.connect(_invalidate_layout)
	add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#152B30")
	style.set_corner_radius_all(12)
	style.set_border_width_all(2)
	style.border_color = Color("#C5AD73")
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	panel.add_child(content)
	content.add_theme_constant_override("separation", 4)
	var title := Label.new()
	title.text = "CHỌN TÀI SẢN ĐỂ BÁN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#FFD58A"))
	content.add_child(title)
	info = Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 22)
	content.add_child(info)
	summary = Label.new()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 22)
	content.add_child(summary)
	var row := HBoxContainer.new()
	content.add_child(row)
	auto_button = Button.new()
	auto_button.text = "BÁN TỰ ĐỘNG"
	auto_button.pressed.connect(_auto_select)
	row.add_child(auto_button)
	auto_button.add_theme_font_size_override("font_size", 19)
	auto_button.custom_minimum_size.y = 42
	auto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell = Button.new()
	sell.custom_minimum_size.y = 42
	sell.add_theme_font_size_override("font_size", 19)
	sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell.pressed.connect(_confirm)
	row.add_child(sell)
	visibility_changed.connect(func():
		if not visible:
			pending = false
			board.clear_selection_visuals()
	)
	hide()

func show_debt(player: PlayerData, amount: int, _reason: String, _recipient: String) -> void:
	debtor = player
	debt = amount
	selected.clear()
	for marker in markers.values():
		remove_child(marker)
		marker.queue_free()
	markers.clear()
	choices.clear()
	info.text = "Phải trả: $%d" % amount
	available = property_manager.get_liquidatable_tiles(player.player_id)
	for tile_id in available:
		var tile: Dictionary = BoardDataManager.get_tile(tile_id)
		var marker := Button.new()
		marker.toggle_mode = true
		marker.add_theme_font_size_override("font_size", 24)
		marker.custom_minimum_size = Vector2(80, 42)
		marker.text = "$%d" % property_manager.get_liquidation_value(tile_id)
		marker.tooltip_text = str(tile.get("name", ""))
		marker.toggled.connect(_toggle.bind(tile_id))
		add_child(marker)
		markers[tile_id] = marker
	move_child(panel, get_child_count() - 1)
	pending = true
	_refresh()
	show()
	board.show_selection_visuals(available, selected)
	_layout_markers()

func _process(_delta: float) -> void:
	if visible:
		_layout_markers()

func _invalidate_layout() -> void:
	_last_layout.clear()

func _layout_markers() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# With the fixed board, projection usually changes only on resize.
	var layout := [size,camera.get_camera_transform(),camera.get_camera_projection(),board.global_transform]
	if layout == _last_layout: return
	_last_layout = layout
	panel.reset_size()
	panel.position = (size - panel.size) * 0.5
	panel.position.y -= 35.0
	for tile_id in markers:
		var marker: Button = markers[tile_id]
		var world: Vector3 = board.to_global(board.get_tile_position(tile_id) + Vector3.UP * 0.65)
		var point := camera.unproject_position(world)
		marker.reset_size()
		marker.position = point - marker.size * 0.5
		marker.visible = not camera.is_position_behind(world) and Rect2(Vector2.ZERO, size).encloses(marker.get_rect()) and not panel.get_rect().intersects(marker.get_rect())

func _toggle(checked: bool, tile_id: int) -> void:
	if not pending:
		return
	if checked and not selected.has(tile_id):
		selected.append(tile_id)
	elif not checked:
		selected.erase(tile_id)
	_refresh()
	board.show_selection_visuals(available, selected)

func _refresh() -> void:
	_last_layout.clear()
	var total: int = 0
	for tile_id in available:
		var checked := selected.has(tile_id)
		markers[tile_id].set_pressed_no_signal(checked)
		markers[tile_id].text = ("✓ " if checked else "") + "$%d" % property_manager.get_liquidation_value(tile_id)
		markers[tile_id].disabled = not pending
		if checked:
			total += property_manager.get_liquidation_value(tile_id)
	summary.text = "Còn thiếu: $%d" % maxi(0, debt - debtor.money - total)
	sell.text = "BÁN %d TÀI SẢN" % selected.size()
	sell.disabled = selected.is_empty() or not pending
	auto_button.disabled = not pending

func _auto_select() -> void:
	if not pending:
		return
	selected.clear()
	var ordered: Array[int] = available.duplicate()
	ordered.sort_custom(func(a: int, b: int): return property_manager.get_liquidation_value(a) < property_manager.get_liquidation_value(b))
	var total: int = debtor.money
	for tile_id in ordered:
		if total >= debt:
			break
		selected.append(tile_id)
		total += property_manager.get_liquidation_value(tile_id)
	_refresh()
	board.show_selection_visuals(available, selected)

func _confirm() -> void:
	if not pending or selected.is_empty():
		return
	pending = false
	_refresh()
	var ids: Array[int] = selected.duplicate()
	sale_requested.emit(ids)
