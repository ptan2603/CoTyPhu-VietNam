extends RefCounted

# Opaque surfaces keep foreground contrast independent of the board/background.
const SURFACE := Color("#102522")
const BORDER := Color("#88A69C")
const TEXT := Color("#F8FCFA")
const MUTED := Color("#CADBD4")
const GOLD := Color("#FFE099")
const INK := Color("#172318")
const FOCUS := Color("#A7FFE0")
const SECONDARY := {
	"normal": Color("#203E36"),
	"hover": Color("#2C5448"),
	"pressed": Color("#16332C"),
	"disabled": Color("#293531"),
}
const PRIMARY := {
	"normal": Color("#F6CD74"),
	"hover": Color("#FFE29B"),
	"pressed": Color("#DFB052"),
}
const DANGER := {
	"normal": Color("#8A3135"),
	"hover": Color("#A23C41"),
	"pressed": Color("#6F2328"),
}

static func style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

static func _focus() -> StyleBoxFlat:
	var box := style(Color.TRANSPARENT, FOCUS)
	box.draw_center = false
	box.set_border_width_all(3)
	box.expand_margin_left = 3
	box.expand_margin_right = 3
	box.expand_margin_top = 3
	box.expand_margin_bottom = 3
	return box

static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	for kind in ["Button", "OptionButton"]:
		for state in SECONDARY:
			var border := Color("#6F857D") if state == "disabled" else BORDER
			t.set_stylebox(state, kind, style(SECONDARY[state], border))
		t.set_stylebox("focus", kind, _focus())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(key, kind, TEXT)
		t.set_color("font_disabled_color", kind, MUTED)
		t.set_color("icon_normal_color", kind, TEXT)
		t.set_color("icon_hover_color", kind, TEXT)
		t.set_color("icon_disabled_color", kind, MUTED)
	for kind in ["Label", "CheckBox", "CheckButton", "PopupMenu", "RichTextLabel", "LineEdit"]:
		t.set_color("font_color", kind, TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_color("font_uneditable_color", "LineEdit", MUTED)
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", FOCUS)
	t.set_color("caret_color", "LineEdit", TEXT)
	t.set_stylebox("normal", "LineEdit", style(Color("#091A18"), BORDER))
	t.set_stylebox("read_only", "LineEdit", style(SECONDARY["disabled"], BORDER))
	t.set_stylebox("focus", "LineEdit", _focus())
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_color("font_disabled_color", "PopupMenu", MUTED)
	t.set_stylebox("panel", "PopupMenu", style(SURFACE, BORDER))
	t.set_stylebox("hover", "PopupMenu", style(SECONDARY["hover"], BORDER))
	t.set_stylebox("panel", "PanelContainer", style(SURFACE, BORDER))
	t.set_constant("separation", "VBoxContainer", 8)
	return t

static func emphasize(button: Button, destructive: bool = false) -> void:
	var colors: Dictionary = DANGER if destructive else PRIMARY
	var border := Color("#FFC2B9") if destructive else Color("#FFF0C4")
	for key in colors:
		var box := style(colors[key], border)
		box.set_border_width_all(2)
		button.add_theme_stylebox_override(key, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, TEXT if destructive else INK)

static func apply_to(node: Node, t: Theme) -> void:
	if node is Control:
		node.theme = t
	for child in node.get_children():
		apply_to(child, t)

# Đêm Hội An palette.
const NIGHT_BG := Color("#101923")
const NIGHT_SURFACE := Color("#192633")
const NIGHT_RAISED := Color("#202F3A")
const NIGHT_LINE := Color("#536875")
const NIGHT_TEXT := Color("#F5F1E8")
const NIGHT_MUTED := Color("#B8C8D2")
const NIGHT_MINT := Color("#68CFC0")
const NIGHT_INK := Color("#202C37")
const NIGHT_DANGER := Color("#FFB8B2")

static func night_panel(fill: Color = NIGHT_SURFACE, radius: int = 16, border: Color = Color.TRANSPARENT, padding: int = 12) -> StyleBoxFlat:
	var box := style(fill, border)
	box.set_corner_radius_all(radius)
	box.set_border_width_all(0 if border.a == 0.0 else 1)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box

static func night() -> Theme:
	var t := build()
	var hover := Color("#304451")
	var disabled := Color("#25313A")
	var colors := {"normal": NIGHT_RAISED, "hover": hover, "pressed": NIGHT_BG, "disabled": disabled}
	for kind in ["Button", "OptionButton"]:
		for state in colors:
			var box := night_panel(colors[state], 12, NIGHT_LINE if state != "disabled" else Color.TRANSPARENT, 10)
			box.content_margin_left = 14
			box.content_margin_right = 14
			t.set_stylebox(state, kind, box)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(key, kind, NIGHT_TEXT)
		t.set_color("font_disabled_color", kind, NIGHT_MUTED)
	t.set_color("font_color", "Label", NIGHT_TEXT)
	t.set_color("default_color", "RichTextLabel", NIGHT_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", NIGHT_MUTED)
	t.set_stylebox("normal", "LineEdit", night_panel(NIGHT_BG, 10, NIGHT_LINE, 8))
	t.set_stylebox("read_only", "LineEdit", night_panel(disabled, 10, NIGHT_LINE, 8))
	t.set_stylebox("panel", "PanelContainer", night_panel())
	t.set_stylebox("panel", "PopupMenu", night_panel(NIGHT_BG, 12, NIGHT_LINE, 6))
	t.set_stylebox("hover", "PopupMenu", night_panel(NIGHT_RAISED, 8, Color.TRANSPARENT, 6))
	return t

static func night_action(button: Button, destructive: bool = false) -> void:
	var colors := {"normal": Color("#F4BA62"), "hover": Color("#FFD48E"), "pressed": Color("#DCA352")}
	if destructive:
		colors = {"normal": Color("#7B3239"), "hover": Color("#983C46"), "pressed": Color("#5F242B")}
	for key in colors:
		var box := night_panel(colors[key], 14, Color.TRANSPARENT, 9)
		box.content_margin_left = 14
		box.content_margin_right = 14
		button.add_theme_stylebox_override(key, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, NIGHT_TEXT if destructive else NIGHT_INK)
