class_name PropertyPanel
extends Control

signal decision_made(level: int)

var decision_pending: bool = false
var selected_level: int = -1
var current_player: PlayerData
var properties: PropertyManager
var current_tile: int = -1
var heading: Label
var details: Label
var options: VBoxContainer
var summary: Label
var buy_button: Button
var skip_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.07, 0.76)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer_scroll := ScrollContainer.new()
	add_child(outer_scroll)
	outer_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_scroll.follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 360
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#152B30")
	style.set_corner_radius_all(12)
	style.set_border_width_all(2)
	style.border_color = Color("#C5AD73")
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 22)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(details)
	options = VBoxContainer.new()
	content.add_child(options)
	summary = Label.new()
	content.add_child(summary)
	buy_button = Button.new()
	buy_button.text = "Xác nhận mua"
	buy_button.custom_minimum_size.y = 40
	buy_button.pressed.connect(_buy)
	content.add_child(buy_button)
	skip_button = Button.new()
	skip_button.text = "Bỏ qua"
	skip_button.custom_minimum_size.y = 36
	skip_button.pressed.connect(_finish.bind(-1))
	content.add_child(skip_button)
	hide()

func show_property(tile: Dictionary, player: PlayerData, manager: PropertyManager) -> void:
	current_player = player
	properties = manager
	current_tile = player.tile_position
	selected_level = -1
	heading.text = str(tile.get("name", ""))
	var is_land: bool = str(tile.get("type", "")) == "property"
	var max_level: int = properties.get_max_initial_level(player.player_id, current_tile)
	details.text = "Tiền mặt: $%d" % player.money
	if is_land:
		details.text += "\nLần mua nhà thứ %d | Tối đa %d nhà" % [player.property_purchase_count + 1, max_level]
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	for level in range(1 if is_land else 0, 6 if is_land else 1):
		var button := Button.new()
		var title: String = "Khách sạn" if level == 5 else ("%d nhà" % level if is_land else "Mua tài sản")
		var price: int = properties.get_price(current_tile) + mini(level, 4) * int(tile.get("house_price", 0))
		if level == 5:
			price += int(tile.get("hotel_price", 0))
		var rent: int = properties.get_rent_at_level(current_tile, level)
		if str(tile.get("type", "")) in ["station", "utility"]:
			rent = properties.get_transport_utility_rent(current_tile, player.player_id, true)
		if is_land and level > max_level:
			title += " | Khóa"
		elif not properties.can_buy(player.player_id, current_tile, level):
			title += " | Không đủ điều kiện"
		button.text = "%s — $%d | Thuê $%d" % [title, price, rent]
		button.custom_minimum_size.y = 38
		button.toggle_mode = true
		button.button_group = group
		button.disabled = not properties.can_buy(player.player_id, current_tile, level)
		button.pressed.connect(_select.bind(level))
		options.add_child(button)
	decision_pending = true
	_update_summary()
	show()

func _select(level: int) -> void:
	selected_level = level
	_update_summary()

func _update_summary() -> void:
	buy_button.disabled = selected_level < 0 or not properties.can_buy(current_player.player_id, current_tile, selected_level)
	if selected_level < 0:
		summary.text = "Chọn công trình hoặc bỏ qua."
	else:
		var price: int = properties.get_purchase_price(current_tile, selected_level)
		summary.text = "Tổng giá: $%d\nCòn lại: $%d" % [price, current_player.money - price]

func _buy() -> void:
	if not buy_button.disabled:
		_finish(selected_level)

func _finish(level: int) -> void:
	if not decision_pending:
		return
	decision_pending = false
	hide()
	decision_made.emit(level)
