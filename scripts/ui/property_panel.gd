
class_name PropertyPanel
extends Control

signal decision_made(buy: bool)

var property_name_label: Label
var price_label: Label
var rent_label: Label
var money_label: Label
var remaining_label: Label
var message_label: Label

var buy_button: Button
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

	# Lop nen toi
	var background := ColorRect.new()

	background.color = Color(0, 0, 0, 0.55)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	background.mouse_filter = \
		Control.MOUSE_FILTER_STOP

	# Can giua popup
	var center := CenterContainer.new()

	add_child(center)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 300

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
			side, 18
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation", 12
	)

	margin.add_child(content)

	var title := Label.new()

	title.text = "MUA BẤT ĐỘNG SẢN"

	title.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override(
		"font_size", 22
	)

	title.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(title)

	content.add_child(HSeparator.new())

	property_name_label = Label.new()

	property_name_label.add_theme_font_size_override(
		"font_size", 24
	)

	property_name_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	property_name_label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	content.add_child(property_name_label)

	price_label = Label.new()
	content.add_child(price_label)

	rent_label = Label.new()
	content.add_child(rent_label)

	content.add_child(HSeparator.new())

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
		"separation", 10
	)

	content.add_child(buttons)

	buy_button = Button.new()

	buy_button.text = "Mua đất"

	buy_button.custom_minimum_size.y = 45

	buy_button.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	buy_button.pressed.connect(
		_on_buy_pressed
	)

	buttons.add_child(buy_button)

	skip_button = Button.new()

	skip_button.text = "Bỏ qua"

	skip_button.custom_minimum_size.y = 45

	skip_button.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	skip_button.pressed.connect(
		_on_skip_pressed
	)

	buttons.add_child(skip_button)


func show_property(
	tile: Dictionary,
	player: PlayerData,
	price: int,
	rent: int,
	can_purchase: bool
) -> void:

	property_name_label.text = \
		str(tile.get("name", "Unknown"))

	price_label.text = \
		"Giá mua: $%d" % price

	rent_label.text = \
		"Tiền thuê: $%d" % rent

	money_label.text = \
		"Tiền hiện tại: $%d" % player.money

	remaining_label.text = \
		"Tiền sau khi mua: $%d" % (
			player.money - price
		)

	buy_button.disabled = not can_purchase

	if can_purchase:
		message_label.text = \
			"Bạn có muốn mua ô đất này không?"

		message_label.add_theme_color_override(
			"font_color",
			Color("#81C784")
		)

	else:
		message_label.text = \
			"Bạn không thể mua ô đất này"

		message_label.add_theme_color_override(
			"font_color",
			Color("#EF5350")
		)

	decision_pending = true

	show()


func _on_buy_pressed() -> void:
	if buy_button.disabled:
		return

	finish_decision(true)


func _on_skip_pressed() -> void:
	finish_decision(false)


func finish_decision(buy: bool) -> void:
	if not decision_pending:
		return

	decision_pending = false

	hide()

	decision_made.emit(buy)
