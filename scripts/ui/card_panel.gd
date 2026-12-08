
class_name CardPanel
extends Control

signal card_confirmed

var card_style: StyleBoxFlat
var deck_label: Label
var title_label: Label
var description_label: Label
var confirm_button: Button


func _ready() -> void:
	create_interface()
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

	background.mouse_filter = \
		Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()

	add_child(center)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var panel := PanelContainer.new()

	panel.custom_minimum_size = \
		Vector2(320, 300)

	card_style = StyleBoxFlat.new()

	card_style.bg_color = Color("#E91E63")
	card_style.set_corner_radius_all(14)
	card_style.set_border_width_all(2)
	card_style.border_color = Color("#FFFFFF")

	panel.add_theme_stylebox_override(
		"panel",
		card_style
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
			20
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation",
		16
	)

	margin.add_child(content)

	deck_label = Label.new()

	deck_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	deck_label.add_theme_font_size_override(
		"font_size",
		28
	)

	content.add_child(deck_label)

	content.add_child(HSeparator.new())

	title_label = Label.new()

	title_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title_label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	title_label.add_theme_font_size_override(
		"font_size",
		22
	)

	content.add_child(title_label)

	description_label = Label.new()

	description_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	description_label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	description_label.custom_minimum_size.y = 80

	description_label.add_theme_font_size_override(
		"font_size",
		18
	)

	content.add_child(description_label)

	confirm_button = Button.new()

	confirm_button.text = "Xác nhận"

	confirm_button.custom_minimum_size.y = 44

	confirm_button.pressed.connect(
		_on_confirm_pressed
	)

	content.add_child(confirm_button)


func show_card(
	deck_type: String,
	card: Dictionary
) -> void:

	var text_color: Color = Color.WHITE

	if deck_type == "chance":
		deck_label.text = "CƠ HỘI"
		card_style.bg_color = Color("#E91E63")
	else:
		deck_label.text = "KHÍ VẬN"
		card_style.bg_color = Color("#FFC107")
		text_color = Color("#403000")

	for label in [
		deck_label,
		title_label,
		description_label
	]:
		label.add_theme_color_override(
			"font_color",
			text_color
		)

	title_label.text = str(
		card.get("title", "")
	)

	description_label.text = str(
		card.get("description", "")
	)

	confirm_button.disabled = false

	show()

	confirm_button.grab_focus()


func _on_confirm_pressed() -> void:
	if not visible:
		return

	confirm_button.disabled = true

	hide()

	card_confirmed.emit()
