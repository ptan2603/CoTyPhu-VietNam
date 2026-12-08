
class_name BuildingPanel
extends Control

signal panel_closed

@onready var player_manager = $"../../PlayerManager"
@onready var property_manager = $"../../PropertyManager"
@onready var building_manager = $"../../BuildingManager"
@onready var turn_manager = $"../../TurnManager"

var title_label: Label
var money_label: Label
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

	background.color = Color(0, 0, 0, 0.55)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	background.mouse_filter = \
		Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()

	add_child(center)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 320

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#192831")
	style.set_corner_radius_all(12)
	style.set_border_width_all(2)
	style.border_color = Color("#405360")

	panel.add_theme_stylebox_override(
		"panel",
		style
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
			side, 16
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation", 10
	)

	margin.add_child(content)

	var title := Label.new()

	title.text = "QUẢN LÝ XÂY DỰNG"

	title.add_theme_font_size_override(
		"font_size", 22
	)

	title.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(title)

	title_label = Label.new()
	content.add_child(title_label)

	money_label = Label.new()
	content.add_child(money_label)

	content.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()

	scroll.custom_minimum_size.y = 320

	scroll.size_flags_vertical = \
		Control.SIZE_EXPAND_FILL

	scroll.horizontal_scroll_mode = \
		ScrollContainer.SCROLL_MODE_DISABLED

	content.add_child(scroll)

	property_list = VBoxContainer.new()

	property_list.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	property_list.add_theme_constant_override(
		"separation", 8
	)

	scroll.add_child(property_list)

	var close_button := Button.new()

	close_button.text = "Đóng"

	close_button.custom_minimum_size.y = 42

	close_button.pressed.connect(
		close_panel
	)

	content.add_child(close_button)


func open_panel() -> void:
	if not building_manager.is_build_phase():
		return

	refresh_properties()

	show()


func close_panel() -> void:
	if not visible:
		return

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

	title_label.text = player.player_name

	money_label.text = \
		"Tiền hiện tại: $%d" % player.money

	var property_count: int = 0

	for tile_id in player.owned_properties:
		var tile: Dictionary = \
			BoardDataManager.get_tile(tile_id)

		if str(tile.get("type", "")) != "property":
			continue

		if property_manager.get_owner_id(tile_id) != player.player_id:
			continue

		create_property_card(
			player,
			tile_id
		)

		property_count += 1

	if property_count == 0:
		var empty_label := Label.new()

		empty_label.text = \
			"Bạn chưa có đất để xây dựng"

		empty_label.autowrap_mode = \
			TextServer.AUTOWRAP_WORD_SMART

		property_list.add_child(empty_label)


func create_property_card(
	player: PlayerData,
	tile_id: int
) -> void:

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var panel := PanelContainer.new()

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#263946")

	style.set_corner_radius_all(6)

	style.set_border_width_all(1)

	style.border_color = Color(
		str(tile.get("color", "#405360"))
	)

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	property_list.add_child(panel)

	var content := VBoxContainer.new()

	panel.add_child(content)

	var name_label := Label.new()

	name_label.text = \
		str(tile.get("name", "Unknown"))

	name_label.add_theme_font_size_override(
		"font_size", 18
	)

	content.add_child(name_label)

	var level: int = \
		building_manager.get_level(tile_id)

	var level_label := Label.new()

	level_label.text = \
		building_manager.get_level_text(tile_id)

	content.add_child(level_label)

	var rent_label := Label.new()

	rent_label.text = \
		"Tiền thuê: $%d" % \
		property_manager.get_rent(tile_id)

	content.add_child(rent_label)

	var build_button := Button.new()

	var cost: int = \
		building_manager.get_build_cost(tile_id)

	if level == 5:
		build_button.text = "Đã có khách sạn"

	elif level == 4:
		build_button.text = \
			"Xây khách sạn - $%d" % cost

	else:
		build_button.text = \
			"Xây nhà - $%d" % cost

	build_button.custom_minimum_size.y = 36

	var error: String = \
		building_manager.get_build_error(
			player.player_id,
			tile_id
		)

	build_button.disabled = \
		not error.is_empty()

	build_button.pressed.connect(
		_on_build_pressed.bind(tile_id)
	)

	content.add_child(build_button)

	if not error.is_empty():
		var error_label := Label.new()

		error_label.text = error

		error_label.autowrap_mode = \
			TextServer.AUTOWRAP_WORD_SMART

		error_label.add_theme_font_size_override(
			"font_size", 13
		)

		error_label.add_theme_color_override(
			"font_color",
			Color("#E8B77B")
		)

		content.add_child(error_label)


func _on_build_pressed(tile_id: int) -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	var success: bool = building_manager.build(
		player.player_id,
		tile_id
	)

	if success:
		turn_manager.set_message(
			"Đã nâng cấp bất động sản"
		)

	refresh_properties()


func _on_turn_state_changed(
	_new_state: int
) -> void:

	if visible:
		close_panel()
