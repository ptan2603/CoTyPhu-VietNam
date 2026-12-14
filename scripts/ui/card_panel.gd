
class_name CardPanel
extends Control

signal card_confirmed

const CHANCE_ART = preload("res://assets/images/cards/chance_card.png")
const FORTUNE_ART = preload("res://assets/images/cards/fortune_card.png")
var artwork: TextureRect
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

	background.color = Color(0.02, 0.05, 0.07, 0.76)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	background.mouse_filter = \
		Control.MOUSE_FILTER_STOP

	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var panel := PanelContainer.new()

	panel.custom_minimum_size = \
		Vector2(360, 0)

	card_style = StyleBoxFlat.new()

	card_style.bg_color = Color("#152B30")
	card_style.set_corner_radius_all(14)
	card_style.set_border_width_all(2)
	card_style.border_color = Color("#A18D59")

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
		8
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
	artwork = TextureRect.new()
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.custom_minimum_size = Vector2(0, 160)
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(artwork)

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

	description_label.custom_minimum_size.y = 48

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

	var text_color: Color = Color("#F5E8C6")

	if deck_type == "chance":
		deck_label.text = "CƠ HỘI"
		artwork.texture = CHANCE_ART
		card_style.border_color = Color("#E98AAE")
	else:
		deck_label.text = "KHÍ VẬN"
		artwork.texture = FORTUNE_ART
		card_style.border_color = Color("#E8D39C")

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
