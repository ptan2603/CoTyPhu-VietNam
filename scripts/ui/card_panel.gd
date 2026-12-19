class_name CardPanel
extends Control

signal card_confirmed

const UI = preload("res://scripts/ui/ui_theme.gd")
const CHANCE_INK := Color("#713745")
const CHANCE_LIGHT := Color("#FFB5A4")
const FORTUNE_INK := Color("#295657")
const FORTUNE_LIGHT := Color("#96DDC7")
const FOIL := Color("#F0BE73")

var artwork: CardMedallion
var card_style: StyleBoxFlat
var name_style: StyleBoxFlat
var name_panel: PanelContainer
var deck_label: Label
var title_label: Label
var description_label: Label
var confirm_button: Button
var deck_title:=""
var choice:=0
var options:=GridContainer.new()
const Market=preload("res://scripts/cards/market_cards.gd")
const Art=preload("res://scripts/ui/celebration.gd")

func enable_choice(enabled:bool)->void:
	confirm_button.disabled=not enabled
	for b in options.get_children(): b.disabled=not enabled

func _choose(index:int)->void:
	if not visible or confirm_button.disabled: return
	choice=index
	_on_confirm_pressed()


# Original vector illustration, drawn directly in Godot so it stays sharp
# without relying on a pasted reference image or the system's emoji font.
class CardMedallion extends Control:
	var ink := Color("#713745")
	var tint := Color("#FFB5A4")
	var action := ""

	func set_card(new_ink: Color, new_tint: Color, new_action: String) -> void:
		ink = new_ink
		tint = new_tint
		action = new_action
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var radius := minf(c.x - 12.0, c.y - 8.0)
		if radius < 10.0:
			return
		var outline := tint.lerp(Color("#F0BE73"), 0.45)
		draw_circle(c, radius, ink.darkened(0.45), true, -1.0, true)
		draw_circle(c, radius * 0.89, ink, true, -1.0, true)
		draw_arc(c, radius - 0.5, 0.0, TAU, 80, outline, 1.6, true)
		draw_arc(c, radius * 0.83, 0.0, TAU, 64, Color(outline, 0.50), 1.0, true)
		for side: float in [-1.0, 1.0]:
			var line_origin := c + Vector2(side * (radius + 15.0), 0.0)
			var line_end := c + Vector2(side * maxf(radius + 15.0, c.x - 22.0), 0.0)
			draw_line(line_origin, line_end, Color(outline, 0.37), 1.0, true)
			_diamond(line_origin, 4.0, outline)
			_diamond(c + Vector2(side * radius * 0.58, -radius * 0.36), 5.0, tint)
			_diamond(c + Vector2(side * radius * 0.57, radius * 0.38), 3.0, tint)
		match action:
			"box":
				draw_rect(Rect2(c+Vector2(-26,-7),Vector2(52,34)),tint)
				draw_rect(Rect2(c+Vector2(-30,-15),Vector2(60,12)),outline)
				draw_rect(Rect2(c+Vector2(-4,-15),Vector2(8,42)),ink)
				for s in [-1,1]:
					draw_arc(c+Vector2(10*s,-23),10,0,TAU,24,outline,4,true)
				_diamond(c+Vector2(0,-16),7,FOIL)
			"relief","savings","lottery","invest","cashback","lucky","magnet","preserve","delay","receive_money", "pay_money", "tourism_grant", "rent_coupon", "dividend", "double_go", "rent_pass":
				_coin(c, radius, outline)
			"rewind","taxi","flight","traffic","move_to", "move_relative", "visit_festival", "teleport", "swap":
				_compass(c, radius, outline)
			"gold","damage","crew","sponsor","violation","protect_property", "repair", "emergency_repair", "building_grant", "gift_property", "build_coupon", "insurance":
				_roof(c, radius, outline)
			_:
				_lantern(c, radius, outline)

	func _diamond(pos: Vector2, r: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -r), pos + Vector2(r, 0),
			pos + Vector2(0, r), pos + Vector2(-r, 0)]), color)

	func _coin(c: Vector2, r: float, color: Color) -> void:
		draw_circle(c + Vector2(0.0, 4.0), r * 0.44, ink.darkened(0.56), true, -1.0, true)
		draw_circle(c, r * 0.43, color, true, -1.0, true)
		draw_arc(c, r * 0.33, 0.0, TAU, 48, ink.darkened(0.32), 2.0, true)
		_diamond(c, r * 0.19, ink.darkened(0.46))
		_diamond(c, r * 0.09, tint)

	func _compass(c: Vector2, r: float, color: Color) -> void:
		draw_arc(c, r * 0.42, 0.0, TAU, 48, color, 1.6, true)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(r * 0.31, -r * 0.37), c + Vector2(r * 0.10, r * 0.12),
			c + Vector2(-r * 0.34, r * 0.35), c + Vector2(-r * 0.12, -r * 0.13)]), tint)
		_diamond(c, r * 0.08, ink.darkened(0.50))

	func _roof(c: Vector2, r: float, color: Color) -> void:
		var roof := PackedVector2Array([c + Vector2(-0.47, -0.02) * r,
			c + Vector2(-0.24, -0.17) * r, c + Vector2(0.0, -0.39) * r,
			c + Vector2(0.24, -0.17) * r, c + Vector2(0.47, -0.02) * r])
		draw_colored_polygon(roof, color)
		draw_rect(Rect2(c + Vector2(-0.29, -0.01) * r, Vector2(0.58, 0.31) * r), tint)
		draw_rect(Rect2(c + Vector2(-0.075, 0.09) * r, Vector2(0.15, 0.21) * r), ink.darkened(0.47))
		draw_line(c + Vector2(-0.37, 0.30) * r, c + Vector2(0.37, 0.30) * r, color, 2.0, true)

	func _lantern(c: Vector2, r: float, color: Color) -> void:
		var glow := Color(color, 0.12)
		draw_circle(c, r * 0.54, glow, true, -1.0, true)
		draw_ellipse(c, r * 0.31, r * 0.39, color, true, -1.0, true)
		draw_ellipse(c, r * 0.20, r * 0.39, tint, true, -1.0, true)
		draw_line(c + Vector2(0.0, -r * 0.37), c + Vector2(0.0, r * 0.38),
			Color(ink, 0.58), 1.4, true)
		for side: float in [-1.0, 1.0]:
			var y := side * r * 0.34
			draw_line(c + Vector2(-r * 0.19, y), c + Vector2(r * 0.19, y), ink.darkened(0.48), 3.0, true)
		for offset: float in [-0.06, 0.0, 0.06]:
			draw_line(c + Vector2(offset, 0.38) * r, c + Vector2(offset, 0.54) * r, color, 1.7, true)


func _ready() -> void:
	create_interface()
	hide()


func create_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.night()

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.04, 0.055, 0.68)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP

	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var breathing_room := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		breathing_room.add_theme_constant_override("margin_" + side, 16)
	center.add_child(breathing_room)

	var panel := PanelContainer.new()
	panel.name = "CollectibleFrame"
	panel.custom_minimum_size.x = 396
	card_style = UI.night_panel(Color("#192632"), 20, CHANCE_LIGHT, 15)
	card_style.set_border_width_all(2)
	card_style.shadow_color = Color(0.02, 0.03, 0.05, 0.60)
	card_style.shadow_size = 7
	card_style.shadow_offset = Vector2(0.0, 4.0)
	panel.add_theme_stylebox_override("panel", card_style)
	breathing_room.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)

	name_panel = PanelContainer.new()
	name_style = UI.night_panel(CHANCE_INK, 11, CHANCE_LIGHT, 7)
	name_panel.add_theme_stylebox_override("panel", name_style)
	content.add_child(name_panel)
	deck_label = _make_label(14, UI.NIGHT_TEXT)
	deck_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_panel.add_child(deck_label)

	title_label = _make_label(24, UI.NIGHT_TEXT, true)
	content.add_child(title_label)

	artwork = CardMedallion.new()
	artwork.name = "CardMedallion"
	artwork.custom_minimum_size.y = 150
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.resized.connect(artwork.queue_redraw)
	content.add_child(artwork)

	var rules := PanelContainer.new()
	rules.name = "CardRules"
	rules.add_theme_stylebox_override("panel", UI.night_panel(Color("#101C26"), 13, UI.NIGHT_LINE, 11))
	content.add_child(rules)
	var rules_content := VBoxContainer.new()
	rules_content.add_theme_constant_override("separation", 5)
	rules.add_child(rules_content)
	var rules_caption := _make_label(13, FOIL)
	rules_caption.text = "HIỆU ỨNG"
	rules_content.add_child(rules_caption)
	description_label = _make_label(18, UI.NIGHT_TEXT, true)
	description_label.custom_minimum_size.y = 22
	rules_content.add_child(description_label)

	content.add_child(options)
	confirm_button = Button.new()
	confirm_button.text = "XÁC NHẬN"
	confirm_button.custom_minimum_size.y = 44
	UI.night_action(confirm_button)
	confirm_button.pressed.connect(_on_confirm_pressed)
	content.add_child(confirm_button)


func _make_label(font_size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func show_card(deck_type: String, card: Dictionary, bot_name: String = "") -> void:
	if card.get("action")=="move_to" and int(card.get("target",-1))==0:
		card=card.duplicate()
		card.description="Về ô Xuất phát và nhận thưởng theo luật hiện tại."
	var chance := deck_type == "chance"
	var deck_ink := CHANCE_INK if chance else FORTUNE_INK
	var deck_tint := CHANCE_LIGHT if chance else FORTUNE_LIGHT
	deck_label.text = "CƠ HỘI" if chance else "KHÍ VẬN"
	if not bot_name.is_empty():
		deck_label.text += "  •  " + bot_name
	deck_title=deck_label.text
	card_style.border_color = deck_tint
	name_style.bg_color = deck_ink
	name_style.border_color = deck_tint
	artwork.set_card(deck_ink, deck_tint, str(card.get("action", "")))
	title_label.text = str(card.get("title", ""))
	description_label.text = str(card.get("description", ""))
	choice=0
	for b in options.get_children():
		options.remove_child(b)
		b.queue_free()
	var picks:Array=Market.CHOICES.get(str(card.get("action","")),[])
	options.visible=not picks.is_empty() and bot_name.is_empty()
	options.columns=clampi(picks.size(),1,4)
	for i in picks.size():
		var b:=Button.new()
		b.text=picks[i]
		b.custom_minimum_size.y=42
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		UI.night_action(b)
		b.pressed.connect(_choose.bind(i))
		options.add_child(b)
	if not bot_name.is_empty() and not picks.is_empty(): choice=randi_range(0,picks.size()-1)
	confirm_button.disabled = false
	confirm_button.visible = bot_name.is_empty() and picks.is_empty()
	show()
	for old in artwork.get_children(): old.queue_free()
	Art.new().burst(artwork,Art.CHANCE if chance else Art.FORTUNE)
	if options.visible: options.get_child(0).grab_focus()
	if confirm_button.visible:
		confirm_button.grab_focus()


func _on_confirm_pressed() -> void:
	if not visible:
		return
	confirm_button.disabled = true
	hide()
	card_confirmed.emit()
