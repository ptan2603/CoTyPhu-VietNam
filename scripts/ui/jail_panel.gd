
class_name JailPanel
extends Control

signal roll_requested
signal pay_requested
signal card_requested

var player_label: Label
var money_label: Label
var attempts_label: Label
var cards_label: Label

var roll_button: Button
var pay_button: Button
var card_button: Button


func _ready() -> void:
	create_interface()
	hide()


func create_interface() -> void:
	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	mouse_filter = Control.MOUSE_FILTER_STOP

	# Nen toi
	var background := ColorRect.new()

	background.color = Color(0, 0, 0, 0.65)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	# Can giua cua so
	var center := CenterContainer.new()

	add_child(center)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 340

	center.add_child(panel)

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#192831")
	style.border_color = Color("#E5B86B")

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
			20
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation",
		12
	)

	margin.add_child(content)

	# Tieu de
	var title := Label.new()

	title.text = "BẠN ĐANG Ở TÙ"

	title.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override(
		"font_size",
		26
	)

	title.add_theme_color_override(
		"font_color",
		Color("#EF5350")
	)

	content.add_child(title)

	content.add_child(HSeparator.new())

	# Thong tin nguoi choi
	player_label = Label.new()

	player_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	player_label.add_theme_font_size_override(
		"font_size",
		22
	)

	content.add_child(player_label)

	money_label = Label.new()
	content.add_child(money_label)

	attempts_label = Label.new()
	content.add_child(attempts_label)

	cards_label = Label.new()
	content.add_child(cards_label)

	content.add_child(HSeparator.new())

	var instruction := Label.new()

	instruction.text = \
		"Tung đôi hoặc đến lần thử thứ 3 sẽ ra tù miễn phí.\nMỗi lượt được thử một lần."

	instruction.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	content.add_child(instruction)

	# Nut tung xuc xac
	roll_button = Button.new()

	roll_button.text = "Tung xúc xắc ra tù"

	roll_button.custom_minimum_size.y = 48

	roll_button.pressed.connect(
		_on_roll_pressed
	)

	content.add_child(roll_button)

	# Nut tra tien
	pay_button = Button.new()

	pay_button.text = "Trả $50 để ra tù"

	pay_button.custom_minimum_size.y = 48

	pay_button.pressed.connect(
		_on_pay_pressed
	)

	content.add_child(pay_button)

	# Nut su dung the
	card_button = Button.new()

	card_button.text = "Sử dụng thẻ miễn tù"

	card_button.custom_minimum_size.y = 48

	card_button.pressed.connect(
		_on_card_pressed
	)

	content.add_child(card_button)


func show_jail(player: PlayerData, fine: int = 50) -> void:
	if player == null:
		return

	player_label.text = player.player_name

	money_label.text = \
		"Tiền hiện tại: $%d" % player.money

	attempts_label.text = \
		"Số lần thử ra tù: %d/3" % player.jail_turns

	cards_label.text = \
		"Thẻ miễn tù: %d" % player.jail_free_cards

	roll_button.disabled = false

	pay_button.disabled = \
		not player.can_afford(fine)
	pay_button.text = "Trả $%d để ra tù" % fine

	card_button.disabled = \
		player.jail_free_cards <= 0

	card_button.text = \
		"Sử dụng thẻ miễn tù (%d)" % \
		player.jail_free_cards

	show()


func _on_roll_pressed() -> void:
	hide()
	roll_requested.emit()


func _on_pay_pressed() -> void:
	hide()
	pay_requested.emit()


func _on_card_pressed() -> void:
	hide()
	card_requested.emit()
