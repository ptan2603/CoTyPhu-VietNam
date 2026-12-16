extends Control

signal picked(index: int)
const UI = preload("res://scripts/ui/ui_theme.gd")
var heading: Label
var note: Label
var card_row: HBoxContainer
var cards: Array[Button] = []
var can_pick := false

static func shuffled_seats(count: int) -> Array[int]:
	var order: Array[int] = []
	for i in range(count):
		order.append(i)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var element := order[i]
		order[i] = order[j]
		order[j] = element
	return order

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	theme = UI.night()
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.063, 0.085, 0.59)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 22, UI.NIGHT_LINE, 20))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	heading = _label(content, 28)
	note = _label(content, 18)
	note.add_theme_color_override("font_color", UI.NIGHT_MUTED)
	card_row = HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 9)
	content.add_child(card_row)
	hide()

func _label(parent: Container, font_size: int) -> Label:
	var value := Label.new()
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.add_theme_font_size_override("font_size", font_size)
	parent.add_child(value)
	return value

func show_choices(count: int, picker: bool, online: bool) -> void:
	for node in card_row.get_children():
		card_row.remove_child(node)
		node.queue_free()
	cards.clear()
	can_pick = picker
	heading.text = "Chọn người đi đầu"
	note.text = ("Chủ phòng chọn một lá • Tự mở sau 6 giây" if online else "Chọn một lá bất kỳ • Tự mở sau 6 giây") if picker else "Đang chờ chủ phòng chọn một lá…"
	var width := clampf((get_viewport_rect().size.x - 114.0) / float(count), 56.0, 110.0)
	for i in range(count):
		var card := Button.new()
		card.text = "?"
		card.custom_minimum_size = Vector2(width, 120)
		card.tooltip_text = "Lá số %d" % (i + 1)
		card.add_theme_font_size_override("font_size", 43)
		card.add_theme_stylebox_override("normal", UI.night_panel(Color("#67463D"), 12, Color("#D1A373"), 12))
		card.add_theme_stylebox_override("hover", UI.night_panel(Color("#865F4A"), 12, Color("#FFD696"), 12))
		card.add_theme_stylebox_override("disabled", UI.night_panel(Color("#422F31"), 12, Color("#8C6753"), 12))
		card.add_theme_color_override("font_disabled_color", Color("#E4C09B"))
		card.disabled = not picker
		card.pressed.connect(_pick.bind(i))
		card_row.add_child(card)
		cards.append(card)
	show()
	if picker:
		cards[0].grab_focus()

func _pick(index: int) -> void:
	if can_pick and visible and index >= 0 and index < cards.size():
		can_pick = false
		picked.emit(index)

func reveal(index: int, name_value: String) -> void:
	if not visible or index < 0 or index >= cards.size():
		return
	can_pick = false
	heading.text = "%s đi đầu" % name_value
	note.text = "Bắt đầu vòng 1…"
	for card in cards:
		card.disabled = true
	cards[index].text = "✓"
	cards[index].add_theme_stylebox_override("disabled", UI.night_panel(UI.NIGHT_MINT, 12, Color.TRANSPARENT, 10))
	cards[index].add_theme_color_override("font_disabled_color", UI.NIGHT_INK)
