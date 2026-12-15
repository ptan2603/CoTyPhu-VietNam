extends RefCounted

static func style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	for kind in ["Button", "OptionButton"]:
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var bg := Color("#294D43")
			if state == "hover": bg = Color("#38665A")
			if state == "pressed": bg = Color("#203D35")
			if state == "disabled": bg = Color("#263946")
			var box := style(bg, Color("#E8D39C") if state == "focus" else Color("#405360"))
			if state == "focus": box.draw_center = false
			t.set_stylebox(state, kind, box)
		t.set_color("font_color", kind, Color("#F5E8C6"))
		t.set_color("font_disabled_color", kind, Color("#9CAAB2"))
	t.set_color("font_color", "Label", Color("#F1F5F9"))
	t.set_stylebox("panel", "PanelContainer", style(Color("#192831"), Color("#405360")))
	t.set_color("font_hover_color", "Button", Color("#FFFFFF"))
	t.set_color("font_pressed_color", "Button", Color("#FFFFFF"))
	t.set_constant("separation", "VBoxContainer", 8)
	return t

static func apply_to(node: Node, t: Theme) -> void:
	if node is Control:
		node.theme = t
		return
	for child in node.get_children():
		apply_to(child, t)
