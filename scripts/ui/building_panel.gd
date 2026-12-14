class_name BuildingPanel
extends Control

signal sale_requested(tile_ids: Array[int])
@onready var property_manager = $"../../PropertyManager"
@onready var building_manager = $"../../BuildingManager"
var info: Label
var summary: Label
var items: VBoxContainer
var sell: Button
var selected: Array[int] = []
var pending: bool = false
var debtor: PlayerData
var debt: int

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
	panel.custom_minimum_size.x = 340
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#152B30")
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color("#C5AD73")
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	var title := Label.new()
	title.text = "THANH LÝ TÀI SẢN"
	title.add_theme_font_size_override("font_size", 23)
	content.add_child(title)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 220
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	items = VBoxContainer.new()
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(items)
	summary = Label.new()
	content.add_child(summary)
	sell = Button.new()
	sell.custom_minimum_size.y = 44
	sell.pressed.connect(_confirm)
	content.add_child(sell)
	hide()

func show_debt(player: PlayerData, amount: int, reason: String, recipient: String) -> void:
	debtor = player
	debt = amount
	selected.clear()
	for child in items.get_children():
		items.remove_child(child)
		child.queue_free()
	info.text = "%s\n%s → %s\nPhải trả: $%d | Hiện có: $%d\nChọn đất và toàn bộ công trình để bán." % [player.player_name, reason, recipient, amount, player.money]
	var ids: Array[int] = property_manager.get_liquidatable_tiles(player.player_id)
	for tile_id in ids:
		var tile: Dictionary = BoardDataManager.get_tile(tile_id)
		var check := CheckBox.new()
		var level_text: String = building_manager.get_level_text(tile_id)
		if str(tile.get("type", "")) != "property":
			level_text = "Bất động sản"
		check.text = "%s\n%s | +$%d" % [str(tile.get("name", "")), level_text, property_manager.get_liquidation_value(tile_id)]
		check.toggled.connect(_toggle.bind(tile_id))
		items.add_child(check)
	pending = true
	_refresh()
	show()

func _toggle(checked: bool, tile_id: int) -> void:
	if checked:
		if not selected.has(tile_id):
			selected.append(tile_id)
	else:
		selected.erase(tile_id)
	_refresh()

func _refresh() -> void:
	var total: int = 0
	for tile_id in selected:
		total += property_manager.get_liquidation_value(tile_id)
	summary.text = "Đã chọn: %d | Tiền bán: $%d\nCòn thiếu sau bán: $%d" % [selected.size(), total, maxi(0, debt - debtor.money - total)]
	sell.text = "Xác nhận bán %d tài sản" % selected.size()
	sell.disabled = selected.is_empty() or not pending

func _confirm() -> void:
	if not pending or selected.is_empty():
		return
	pending = false
	sell.disabled = true
	var ids: Array[int] = selected.duplicate()
	sale_requested.emit(ids)
