extends RefCounted

const BACKGROUND = preload("res://assets/images/backgrounds/menu_background.webp")
const LOGO = preload("res://assets/images/branding/game_logo.png")

static func add_background(parent: Control) -> void:
	var image := TextureRect.new()
	image.texture = BACKGROUND
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.09, 0.10, 0.48)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func add_logo(parent: Control, height: float) -> void:
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size.y = height
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(logo)

static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.13, 0.15, 0.94)
	style.border_color = Color("#BBA36D")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style

static func build_theme() -> Theme:
	var t := preload("res://scripts/ui/ui_theme.gd").build()
	for kind in ["Button", "OptionButton"]:
		for state in ["normal", "hover", "pressed"]:
			var style := t.get_stylebox(state, kind).duplicate() as StyleBoxFlat
			style.border_color = Color("#E8D39C") if state == "hover" else Color("#A18D59")
			t.set_stylebox(state, kind, style)
	return t
