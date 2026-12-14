
class_name UpgradePanel
extends Control

signal decision_made(upgrade: bool)

var property_name_label: Label
var current_level_label: Label
var next_level_label: Label

var current_rent_label: Label
var next_rent_label: Label

var cost_label: Label
var money_label: Label
var remaining_label: Label

var bonus_label: Label
var message_label: Label

var upgrade_button: Button
var skip_button: Button

var decision_pending: bool = false


func _ready() -> void:
	create_interface()
	hide()


func create_interface() -> void:
	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	mouse_filter = Control.MOUSE_FILTER_STOP

	var background := ColorRect.new()

	background.color = Color(0.02, 0.05, 0.07, 0.76)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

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

	center.add_child(panel)

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#152B30")
	style.border_color = Color("#C5AD73")

	style.set_corner_radius_all(12)
	style.set_border_width_all(2)

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	var margin := MarginContainer.new()

	for side in [
		"margin_left",
		"margin_right",
		"margin_top",
		"margin_bottom"
	]:
		margin.add_theme_constant_override(
			side,
			18
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation",
		10
	)

	margin.add_child(content)

	var title := Label.new()

	title.text = "NÂNG CẤP BẤT ĐỘNG SẢN"

	title.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override(
		"font_size",
		22
	)

	title.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(title)

	content.add_child(HSeparator.new())

	property_name_label = Label.new()

	property_name_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	property_name_label.add_theme_font_size_override(
		"font_size",
		24
	)

	content.add_child(property_name_label)

	current_level_label = Label.new()
	content.add_child(current_level_label)

	next_level_label = Label.new()
	content.add_child(next_level_label)

	content.add_child(HSeparator.new())

	current_rent_label = Label.new()
	content.add_child(current_rent_label)

	next_rent_label = Label.new()

	next_rent_label.add_theme_color_override(
		"font_color",
		Color("#81C784")
	)

	content.add_child(next_rent_label)

	bonus_label = Label.new()

	bonus_label.add_theme_color_override(
		"font_color",
		Color("#81C784")
	)

	content.add_child(bonus_label)

	content.add_child(HSeparator.new())

	cost_label = Label.new()
	content.add_child(cost_label)

	money_label = Label.new()
	content.add_child(money_label)

	remaining_label = Label.new()
	content.add_child(remaining_label)

	message_label = Label.new()

	message_label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	content.add_child(message_label)

	var buttons := HBoxContainer.new()

	buttons.add_theme_constant_override(
		"separation",
		10
	)

	content.add_child(buttons)

	upgrade_button = Button.new()

	upgrade_button.custom_minimum_size.y = 46

	upgrade_button.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	upgrade_button.pressed.connect(
		_on_upgrade_pressed
	)

	buttons.add_child(upgrade_button)

	skip_button = Button.new()

	skip_button.text = "Bỏ qua"

	skip_button.custom_minimum_size.y = 46

	skip_button.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	skip_button.pressed.connect(
		_on_skip_pressed
	)

	buttons.add_child(skip_button)


func show_upgrade(
	tile: Dictionary,
	player: PlayerData,
	current_level: int,
	cost: int,
	current_rent: int,
	next_rent: int,
	has_color_bonus: bool,
	build_error: String
) -> void:

	property_name_label.text = str(
		tile.get("name", "Bất động sản")
	)

	property_name_label.add_theme_color_override(
		"font_color",
		Color(str(tile.get("color", "#E8D39C")))
	)

	current_level_label.text = \
		"Hiện tại: %s" % \
		get_level_name(current_level)

	next_level_label.text = \
		"Sau nâng cấp: %s" % \
		get_level_name(current_level + 1)

	current_rent_label.text = \
		"Tiền thuê hiện tại: $%d" % current_rent

	next_rent_label.text = \
		"Tiền thuê sau nâng cấp: $%d" % next_rent

	bonus_label.visible = has_color_bonus

	bonus_label.text = \
		"Bonus đủ nhóm màu: x2 tiền thuê"

	cost_label.text = \
		"Chi phí nâng cấp: $%d" % cost

	money_label.text = \
		"Tiền hiện tại: $%d" % player.money

	remaining_label.text = \
		"Tiền sau nâng cấp: $%d" % \
		(player.money - cost)

	if current_level == 4:
		upgrade_button.text = "Xây khách sạn"
	else:
		upgrade_button.text = "Xây nhà"

	upgrade_button.disabled = \
		not build_error.is_empty()

	if build_error.is_empty():
		message_label.text = \
			"Bạn có muốn nâng cấp bất động sản?"

		message_label.add_theme_color_override(
			"font_color",
			Color("#E8D39C")
		)

	else:
		message_label.text = build_error

		message_label.add_theme_color_override(
			"font_color",
			Color("#EF5350")
		)

	decision_pending = true

	show()


func get_level_name(level: int) -> String:
	if level <= 0:
		return "Đất trống"

	if level >= 5:
		return "1 khách sạn"

	return "%d nhà" % level


func _on_upgrade_pressed() -> void:
	if upgrade_button.disabled:
		return

	finish_decision(true)


func _on_skip_pressed() -> void:
	finish_decision(false)


func finish_decision(upgrade: bool) -> void:
	if not decision_pending:
		return

	decision_pending = false

	hide()

	decision_made.emit(upgrade)
