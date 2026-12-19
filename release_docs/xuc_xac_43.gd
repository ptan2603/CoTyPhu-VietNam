extends "res://scripts/ui/foyer_layout.gd"

const Dice = preload("res://scripts/ui/dice_stage.gd")
var preview := preload("res://scripts/ui/dice_showcase.gd").new()
var faces := Vector2i(3,5)
var mode := 0
var keys := [[],[]]
var speeds := []
var info: Label

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#081720")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mount()
	caption(frame,"PHỐ HỘI     /     Xúc xắc 3D",12,0,720,72,32,GOLD)
	caption(frame,"v4.5.0     •     BÀN THỬ",736,0,410,72,19,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var surface := panel(frame,0,86,734,482,Color("#103139"),Color("#3d736e"),26)
	place(surface,preview,14,16,706,438)
	var controls := panel(frame,752,86,408,482)
	for i in 2:
		caption(controls,"Ngà voi" if i==0 else "Ngọc bích",24,16+i*112,348,40,23,GOLD if i==0 else MINT)
		for j in 6:
			keys[i].append(action(controls,str(j+1),24+j*61,64+i*112,54,54,_choose.bind(i,j+1),22))
	caption(controls,"Tốc độ",24,247,348,38,23)
	for i in 3:
		speeds.append(action(controls,Dice.MODES[i],24+i*123,294,115,50,_speed.bind(i),17))
	info = caption(controls,"",24,349,360,45,17,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	action(controls,"Tung thử",24,400,222,58,toss,22,"primary")
	action(controls,"Thử đôi",256,400,128,58,_double,19)
	caption(frame,"Space    Tung / Bỏ qua       •       D    Thử đôi       •       1 – 3    Tốc độ",12,582,952,68,19,DIM)
	caption(frame,"F8    Thoát",962,582,184,68,19,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	_mark()
	preview.roll(faces.x,faces.y,2,false)

func _mark() -> void:
	for i in 2:
		for j in 6:
			_select(keys[i][j],faces[i]==j+1,GOLD if i==0 else MINT)
	for i in 3: _select(speeds[i],mode==i,MINT)
	info.text = ["1,25 giây","0,54 giây","Hiện kết quả ngay"][mode] if Engine.get_meta("ctp_night_fx",true) else "Hiệu ứng động bàn cờ đang tắt"

func _select(b: Button, active: bool, ink: Color) -> void:
	b.focus_mode = FOCUS_NONE
	b.add_theme_color_override("font_color",ink if active else UI.NIGHT_TEXT)
	b.add_theme_stylebox_override("normal",UI.night_panel(Color("#0c202b") if active else Color("#203747"),12,ink if active else EDGE,3))

func _choose(side: int,value: int) -> void:
	faces[side] = value
	toss()

func _speed(i: int) -> void:
	mode = i
	toss()

func _double() -> void:
	faces = Vector2i.ONE*(faces.x%6+1)
	toss()

func toss() -> void:
	_mark()
	preview.roll(faces.x,faces.y,mode)

func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode == KEY_SPACE:
		if preview.view.landed: toss()
		else: preview.skip()
	elif e.keycode==KEY_D: _double()
	elif e.keycode>=KEY_1 and e.keycode<=KEY_3: _speed(e.keycode-KEY_1)
	else: return
	get_viewport().set_input_as_handled()
