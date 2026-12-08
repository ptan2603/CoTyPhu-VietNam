
class_name BuildingPanel
extends Control

signal panel_closed

@onready var player_manager = \
	$"../../PlayerManager"

@onready var property_manager = \
	$"../../PropertyManager"

@onready var building_manager = \
	$"../../BuildingManager"

@onready var turn_manager = \
	$"../../TurnManager"

var title_label: Label
var money_label: Label
var summary_label: Label

var property_list: VBoxContainer


func _ready() -> void:
	create_interface()

	turn_manager.state_changed.connect(
		_on_turn_state_changed
	)

	hide()


func create_interface() -> void:
	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	mouse_filter = Control.MOUSE_FILTER_STOP

	var background := ColorRect.new()

	background.color = Color(0, 0, 0, 0.65)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var center := CenterContainer.new()

	add_child(center)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 350

	panel.add_theme_stylebox_override(
		"panel",
		create_style(Color("#192831"))
	)

	center.add_child(panel)

	var margin := MarginContainer.new()

	for side in [
		"margin_left",
		"margin_right",
		"margin_top",
		"margin_bottom"
	]:
		margin.add_theme_constant_override(
			side,
			16
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation",
		10
	)

	margin.add_child(content)

	title_label = Label.new()

	title_label.text = "QUẢN LÝ TÀI SẢN"

	title_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title_label.add_theme_font_size_override(
		"font_size",
		24
	)

	title_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(title_label)

	money_label = Label.new()

	money_label.add_theme_font_size_override(
		"font_size",
		22
	)

	content.add_child(money_label)

	summary_label = Label.new()

	content.add_child(summary_label)

	content.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()

	scroll.custom_minimum_size.y = 320

	scroll.horizontal_scroll_mode = \
		ScrollContainer.SCROLL_MODE_DISABLED

	content.add_child(scroll)

	property_list = VBoxContainer.new()

	property_list.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	property_list.add_theme_constant_override(
		"separation",
		10
	)

	scroll.add_child(property_list)

	content.add_child(HSeparator.new())

	var close_button := Button.new()

	close_button.text = "Đóng"

	close_button.custom_minimum_size.y = 44

	close_button.pressed.connect(close_panel)

	content.add_child(close_button)


func create_style(
	background_color: Color
) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = background_color

	style.border_color = Color("#405360")

	style.set_border_width_all(1)

	style.set_corner_radius_all(8)

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 10

	return style


func open_panel() -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if not property_manager.can_manage_assets(
		player.player_id
	):
		return

	refresh_properties()

	show()


func close_panel() -> void:
	hide()

	panel_closed.emit()


func refresh_properties() -> void:
	for child in property_list.get_children():
		property_list.remove_child(child)
		child.queue_free()

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	title_label.text = \
		"QUẢN LÝ TÀI SẢN\n%s" % \
		player.player_name

	money_label.text = \
		"Tiền hiện tại: $%d" % player.money

	var mortgage_count: int = 0

	for tile_id in player.owned_properties:
		if property_manager.is_mortgaged(tile_id):
			mortgage_count += 1

	summary_label.text = \
		"Tài sản: %d | Thế chấp: %d" % [
			player.owned_properties.size(),
			mortgage_count
		]

	if player.owned_properties.is_empty():

		var empty_label := Label.new()

		empty_label.text = \
			"Bạn chưa sở hữu bất động sản"

		property_list.add_child(empty_label)

		return

	for tile_id in player.owned_properties:

		property_list.add_child(
			create_property_card(
				player,
				tile_id
			)
		)


func create_property_card(
	player: PlayerData,
	tile_id: int
) -> PanelContainer:

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var card := PanelContainer.new()

	card.add_theme_stylebox_override(
		"panel",
		create_style(Color("#263946"))
	)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation",
		6
	)

	card.add_child(content)

	var color_strip := ColorRect.new()

	color_strip.custom_minimum_size.y = 7

	color_strip.color = Color(
		str(tile.get("color", "#607D8B"))
	)

	content.add_child(color_strip)

	var name_label := Label.new()

	name_label.text = str(
		tile.get("name", "Bất động sản")
	)

	name_label.add_theme_font_size_override(
		"font_size",
		18
	)

	content.add_child(name_label)

	var level: int = \
		building_manager.get_level(tile_id)

	var mortgaged: bool = \
		property_manager.is_mortgaged(tile_id)

	var status := Label.new()

	if mortgaged:
		status.text = "ĐANG THẾ CHẤP"

		status.add_theme_color_override(
			"font_color",
			Color("#EF5350")
		)

	elif str(tile.get("type", "")) == "property":

		status.text = \
			building_manager.get_level_text(tile_id)

	else:
		status.text = "Tài sản đang hoạt động"

	content.add_child(status)

	var rent_label := Label.new()

	rent_label.text = "Tiền thuê: $%d" % \
		property_manager.get_rent(tile_id)

	content.add_child(rent_label)

	if property_manager.has_color_bonus(
		player.player_id,
		tile_id
	):

		var bonus := Label.new()

		bonus.text = "Bonus nhóm màu: x2"

		bonus.add_theme_color_override(
			"font_color",
			Color("#81C784")
		)

		content.add_child(bonus)

	# Nut ban nha hoac khach san
	if level > 0:

		var sell_button := Button.new()

		var sell_price: int = \
			building_manager.get_sell_price(tile_id)

		if level == 5:
			sell_button.text = \
				"Bán khách sạn (+$%d)" % sell_price
		else:
			sell_button.text = \
				"Bán 1 nhà (+$%d)" % sell_price

		var sell_error: String = \
			building_manager.get_sell_error(
				player.player_id,
				tile_id
			)

		sell_button.disabled = \
			not sell_error.is_empty()

		sell_button.tooltip_text = sell_error

		sell_button.custom_minimum_size.y = 38

		sell_button.pressed.connect(
			_on_sell_pressed.bind(tile_id)
		)

		content.add_child(sell_button)

	# Nut the chap / giai chap
	var mortgage_button := Button.new()

	mortgage_button.custom_minimum_size.y = 38

	var error: String = ""

	if mortgaged:

		mortgage_button.text = \
			"Giải chấp (-$%d)" % \
			property_manager.get_unmortgage_cost(
				tile_id
			)

		error = \
			property_manager.get_unmortgage_error(
				player.player_id,
				tile_id
			)

		mortgage_button.pressed.connect(
			_on_unmortgage_pressed.bind(tile_id)
		)

	else:

		mortgage_button.text = \
			"Thế chấp (+$%d)" % \
			property_manager.get_mortgage_value(
				tile_id
			)

		error = \
			property_manager.get_mortgage_error(
				player.player_id,
				tile_id
			)

		mortgage_button.pressed.connect(
			_on_mortgage_pressed.bind(tile_id)
		)

	mortgage_button.disabled = \
		not error.is_empty()

	mortgage_button.tooltip_text = error

	content.add_child(mortgage_button)

	if not error.is_empty():

		var error_label := Label.new()

		error_label.text = error

		error_label.autowrap_mode = \
			TextServer.AUTOWRAP_WORD_SMART

		error_label.add_theme_font_size_override(
			"font_size",
			13
		)

		error_label.add_theme_color_override(
			"font_color",
			Color("#EF9A9A")
		)

		content.add_child(error_label)

	return card


func _on_sell_pressed(tile_id: int) -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if building_manager.sell_building(
		player.player_id,
		tile_id
	):
		turn_manager.set_message(
			"Đã bán công trình thành công"
		)

	refresh_properties()


func _on_mortgage_pressed(tile_id: int) -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if property_manager.mortgage_property(
		player.player_id,
		tile_id
	):
		turn_manager.set_message(
			"Đã thế chấp tài sản"
		)

	refresh_properties()


func _on_unmortgage_pressed(tile_id: int) -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if property_manager.unmortgage_property(
		player.player_id,
		tile_id
	):
		turn_manager.set_message(
			"Đã giải chấp tài sản"
		)

	refresh_properties()


func _on_turn_state_changed(
	_new_state: int
) -> void:

	if not visible:
		return

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		close_panel()
		return

	if not property_manager.can_manage_assets(
		player.player_id
	):
		close_panel()
