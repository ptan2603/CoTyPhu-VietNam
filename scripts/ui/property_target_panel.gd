class_name PropertyTargetPanel
extends Control

signal target_selected(tile_id: int)
var items: VBoxContainer
var heading: Label
var pending: bool = false
@onready var board: Node3D = $"../../Board"
var markers: Dictionary = {}
var _last_layout: Array = []
var board_mode: bool = false
var outer_scroll: ScrollContainer
var bg: ColorRect
var banner: Label
var cancel_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 0.75)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_scroll = ScrollContainer.new()
	add_child(outer_scroll)
	outer_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_scroll.follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 740
	center.add_child(panel)
	var content := VBoxContainer.new()
	panel.add_child(content)
	content.add_theme_constant_override("separation", 12)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 30)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 480
	content.add_child(scroll)
	items = VBoxContainer.new()
	items.add_theme_constant_override("separation", 8)
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(items)
	banner = Label.new()
	banner.add_theme_font_size_override("font_size", 30)
	banner.add_theme_color_override("font_color", Color("ffe082"))
	banner.add_theme_color_override("font_outline_color", Color("14252e"))
	banner.add_theme_constant_override("outline_size", 8)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(banner)
	cancel_button = Button.new()
	cancel_button.text = "Không tổ chức lễ hội"
	cancel_button.add_theme_font_size_override("font_size", 24)
	cancel_button.pressed.connect(_choose.bind(-1))
	add_child(cancel_button)
	visibility_changed.connect(func():
		if not visible and board_mode:
			_clear_board_mode()
	)
	hide()

func _clear_board_mode() -> void:
	_last_layout.clear()
	board.clear_selection_visuals()
	for marker in markers.values():
		remove_child(marker)
		marker.queue_free()
	markers.clear()
	board_mode = false
	banner.hide()
	cancel_button.hide()

func _process(_delta: float) -> void:
	if not visible or not board_mode:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# With the fixed board, projection usually changes only on resize.
	var layout := [size,camera.get_camera_transform(),camera.get_camera_projection(),board.global_transform]
	if layout == _last_layout: return
	_last_layout = layout
	banner.position = Vector2(0, size.y * 0.38)
	banner.size.x = size.x
	cancel_button.reset_size()
	cancel_button.position = Vector2((size.x - cancel_button.size.x) * 0.5, size.y * 0.46)
	for id in markers:
		var marker: Button = markers[id]
		var world: Vector3 = board.to_global(board.get_tile_position(id) + Vector3.UP * 0.65)
		marker.reset_size()
		var k:=minf(1.0,minf(size.x/1740.0,size.y/990.0))
		marker.scale=Vector2.ONE*k
		marker.position = camera.unproject_position(world) - marker.size*k*0.5

func open_targets(title: String, ids: Array[int], properties: PropertyManager, players: Node, allow_cancel: bool = false) -> void:
	_clear_board_mode()
	board_mode = true
	outer_scroll.hide()
	bg.hide()
	banner.text = title + " — Chọn ô đang sáng"
	banner.show()
	cancel_button.visible = allow_cancel
	var empty: Array[int] = []
	board.show_selection_visuals(ids, empty)
	for tile_id in ids:
		var button := Button.new()
		button.text = "CHỌN"
		button.tooltip_text = str(BoardDataManager.get_tile(tile_id).get("name", ""))
		button.add_theme_font_size_override("font_size", 20)
		button.custom_minimum_size = Vector2(80, 42)
		button.pressed.connect(_choose.bind(tile_id))
		add_child(button)
		markers[tile_id] = button
	pending = true
	show()
	_process(0.0)


func _choose(tile_id: int) -> void:
	if not pending:
		return
	pending = false
	hide()
	target_selected.emit(tile_id)


func open_recipients(ids: Array[int], players: Node) -> void:
	_clear_board_mode()
	outer_scroll.show()
	bg.show()
	heading.text = "Tặng tài sản — Chọn người nhận"
	for child in items.get_children():
		items.remove_child(child)
		child.queue_free()
	for id in ids:
		var player: PlayerData = players.get_player(id)
		var button := Button.new()
		button.text = player.player_name
		button.custom_minimum_size.y = 66
		button.add_theme_font_size_override("font_size", 25)
		button.pressed.connect(_choose.bind(id))
		items.add_child(button)
	pending = true
	show()
