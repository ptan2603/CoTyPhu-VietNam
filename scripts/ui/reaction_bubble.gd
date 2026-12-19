extends Control
const Icon = preload("res://scripts/ui/reaction_icon.gd")
const UI = preload("res://scripts/ui/ui_theme.gd")
const CAPTIONS := ["Chào nhé!","Tuyệt lắm!","Ha ha ha!","Ôi trời ơi!","Lêu lêu!","Thả tim!","Hú vía!","Cố lên!"]
const PAIRS := [0,6,1,7,3,6,5,4]
var seat := 0
var elapsed := 0.0
var lifetime := 3.0
var animated := false
var icon: Control
var tint := Color.WHITE
var box: StyleBoxFlat
var text_label: Label
var tail_up := false
var tail_x := 0.0

static func sticker(kind:int,text:String) -> int:
	if kind==2: return NetworkManager.SOCIAL_EMOTES.find(text)
	if kind==1:
		var index := NetworkManager.SOCIAL_PRESETS.find(text)
		if index>=0: return PAIRS[index]
	return -1

func setup(id:int,who:String,color:Color,kind:int,line:String,motion:bool) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	seat = id
	animated = motion
	tint = color.lightened(0.32)
	box = UI.night_panel(Color("#0b1e2bfc"),20,tint,0)
	box.set_border_width_all(2)
	box.shadow_color = Color("#020b1499")
	box.shadow_offset = Vector2(0,4)
	box.shadow_size = 6
	var n := sticker(kind,line)
	if n>=0 and kind==2: line = CAPTIONS[n]
	var left := 76 if n>=0 else 17
	var font := get_theme_default_font()
	var length := maxf(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x,minf(172,font.get_string_size(who,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x))
	size = Vector2(left+clampf(ceilf(length)+4,110,250)+18,78)
	tail_x = size.x*0.5
	if n>=0:
		icon = Icon.new(n)
		add_child(icon)
		icon.position = Vector2(7,9)
		icon.size = Vector2(60,60)
		icon.pivot_offset = Vector2(30,30)
	else: lifetime = 4.0
	_label(who,left,8,26,16,tint)
	text_label = _label(line,left,31,36,22,Color("#fff5dc"))

func _label(value:String,x:int,y:int,h:int,px:int,ink:Color) -> Label:
	var item := Label.new()
	add_child(item)
	item.mouse_filter = MOUSE_FILTER_IGNORE
	item.position = Vector2(x,y)
	item.size = Vector2(size.x-x-12,h)
	item.text = value
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",ink)
	return item

func step(delta:float) -> void:
	elapsed += delta
	if not animated: return
	modulate.a = smoothstep(0.0,0.11,elapsed)*(1.0-smoothstep(lifetime-0.33,lifetime,elapsed))
	if icon:
		icon.rotation = sin(elapsed*11.0)*0.32*exp(-elapsed*1.9)
		icon.position.y = 9-absf(sin(elapsed*8))*6*exp(-elapsed)

func point_to(x:float,up:bool) -> void:
	var tip := clampf(roundf(x),25,size.x-25)
	if is_equal_approx(tip,tail_x) and tail_up==up: return
	tail_x = tip
	tail_up = up
	queue_redraw()

func _draw() -> void:
	draw_style_box(box,Rect2(Vector2.ZERO,size))
	var p := Vector2(tail_x,0 if tail_up else size.y)
	var sign_y := -1 if tail_up else 1
	var pts := PackedVector2Array([p+Vector2(-11,-sign_y),p+Vector2(0,11*sign_y),p+Vector2(11,-sign_y)])
	draw_colored_polygon(pts,box.bg_color)
	draw_polyline(pts,tint,2,true)
