extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")
const Slots = preload("res://scripts/core/save_slots.gd")
const Cast = preload("res://scripts/pho_hoi/catalog.gd")
const GOLD := Color("#FFD18A")
const MINT := UI.NIGHT_MINT
const DIM := UI.NIGHT_MUTED
const EDGE := Color("#3B5264")
const PAPER := Color("#132534")
const SIZE := Vector2(1160,660)
var frame := Control.new()

func mount() -> void:
	theme = UI.night()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(frame)
	frame.size = SIZE
	resized.connect(fit)
	fit()

func fit() -> void:
	var zoom := minf(size.x/(SIZE.x+32),size.y/(SIZE.y+22))
	frame.scale = Vector2.ONE*zoom
	frame.position = ((size-SIZE*zoom)*0.5).round()

func place(parent: Node, item: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(item)
	item.position = Vector2(x,y)
	item.size = Vector2(w,h)

func panel(parent: Node, x: int, y: int, w: int, h: int, color: Color = PAPER, edge: Color = EDGE, r: int = 20) -> Panel:
	var box := Panel.new()
	box.add_theme_stylebox_override("panel",UI.night_panel(color,r,edge,0))
	place(parent,box,x,y,w,h)
	return box

func caption(parent: Node, value: String, x: int, y: int, w: int, h: int, px: int = 20, tint: Color = UI.NIGHT_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var item := Label.new()
	item.text = value
	item.mouse_filter = MOUSE_FILTER_IGNORE
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.horizontal_alignment = align
	item.add_theme_color_override("font_color",tint)
	item.add_theme_font_size_override("font_size",px)
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(parent,item,x,y,w,h)
	return item

func action(parent: Node, value: String, x: int, y: int, w: int, h: int, callback: Callable, px: int = 20, style: String = "") -> Button:
	var b := Button.new()
	b.text = value
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",px)
	if style in ["primary","danger"]:
		UI.night_action(b,style == "danger")
	else:
		for key in ["normal","hover","pressed","disabled"]:
			var color := Color("#203747") if key == "normal" else (Color("#2C4C5E") if key == "hover" else UI.NIGHT_BG)
			var box := UI.night_panel(color,13,GOLD if key == "hover" else EDGE,4)
			b.add_theme_stylebox_override(key,box)
	b.pressed.connect(callback)
	place(parent,b,x,y,w,h)
	return b
