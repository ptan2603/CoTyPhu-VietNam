class_name PropertyTargetPanel
extends Control

signal target_selected(tile_id: int)
var items: VBoxContainer
var heading: Label
var pending: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.75)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer_scroll := ScrollContainer.new()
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
	hide()

func open_targets(title: String, ids: Array[int], properties: PropertyManager, players: Node, allow_cancel: bool = false) -> void:
	heading.text = title + " — Chọn một tài sản"
	for child in items.get_children():
		items.remove_child(child)
		child.queue_free()
	for tile_id in ids:
		var tile: Dictionary = BoardDataManager.get_tile(tile_id)
		var owner: PlayerData = players.get_player(properties.get_owner_id(tile_id))
		var button := Button.new()
		button.text = "%s | %s | %s" % [str(tile.get("name", "")), owner.player_name, properties.building_manager.get_level_text(tile_id)]
		button.custom_minimum_size.y = 66
		button.add_theme_font_size_override("font_size", 25)
		button.pressed.connect(_choose.bind(tile_id))
		items.add_child(button)
	if allow_cancel:
		var cancel := Button.new()
		cancel.text = "Không tổ chức lễ hội"
		cancel.custom_minimum_size.y = 66
		cancel.add_theme_font_size_override("font_size", 25)
		cancel.pressed.connect(_choose.bind(-1))
		items.add_child(cancel)
	pending = true
	show()

func _choose(tile_id: int) -> void:
	if not pending:
		return
	pending = false
	hide()
	target_selected.emit(tile_id)


func open_recipients(ids: Array[int], players: Node) -> void:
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
