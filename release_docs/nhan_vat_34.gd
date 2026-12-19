extends "res://scripts/ui/foyer_layout.gd"

const Stage = preload("res://scripts/pho_hoi/lobby_stage.gd")
const MOVES := ["Đứng","Đi bộ","Chạy","Nhận tiền","Mất tiền","Vào tù","Đủ màu","Phá sản","Thắng","Mua đất","Xây nhà","Bị phạt"]
const ACCENTS := ["ff8e80","80bfff","86e4a7","ffd47f"]
var stage := Stage.new()
var title: Label
var note: Label
var portraits: Array[Button] = []
var moves: Array[Button] = []
var selected := 0
var motion := 8
var clock := 0.0

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0a1926")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mount()
	caption(frame,"PHỐ HỘI    /    Sân khấu nhân vật",12,0,720,60,30,GOLD)
	caption(frame,"v4.5.0     •     ←   →    Đổi nhân vật     /     F8    Thoát",666,0,484,60,18,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var box := panel(frame,0,68,420,470,Color("12333e"))
	title = caption(box,"",10,9,400,48,29,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	place(box,stage,25,53,370,370)
	note = caption(box,"",8,425,404,36,18,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	for i in Cast.NAMES.size():
		var b := action(frame,"",438+182*(i%4),68+238*(i>>2),173,228,choose.bind(i))
		place(b,Cast.portrait(i,160),6,8,160,160)
		var name_tag := caption(b,Cast.NAMES[i],2,181,169,34,16,UI.NIGHT_TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		name_tag.mouse_filter = MOUSE_FILTER_IGNORE
		portraits.append(b)
	var keys := ["1","2","3","4","5","6","7","8","9","M","X","P"]
	for i in MOVES.size():
		moves.append(action(frame,"%s   %s" % [keys[i],MOVES[i]],(i%6)*195,546+(floori(i/6.0))*58,184,51,play.bind(i),16))
	choose(selected)

func mark(items: Array[Button], index: int) -> void:
	for i in items.size():
		items[i].add_theme_stylebox_override("normal",UI.night_panel(Color("275060") if i==index else PAPER,13,GOLD if i==index else EDGE,0))

func choose(index: int) -> void:
	selected = posmod(index,Cast.NAMES.size())
	title.text = Cast.NAMES[selected]
	stage.display(selected,Color(ACCENTS[selected%4]))
	mark(portraits,selected)
	play(motion)

func play(index: int) -> void:
	motion = index
	mark(moves,index)
	clock = 0.0
	note.text = MOVES[index]+("    •    Nhấn lại để xem" if index >= 3 and index != 8 else "")
	var a := stage.actor
	a.reset_pose()
	match index:
		1,2: a.begin_step(index==2)
		3,4,5,6,7: a.react(index-2)
		8: a.victory()
		9,10,11: a.react(index-3)

func _process(delta: float) -> void:
	if motion != 1 and motion != 2: return
	var a := stage.actor
	clock += delta*(3.6 if motion==2 else 2.15)
	if clock>=1.0:
		clock = fmod(clock,1.0)
		a.begin_step(motion==2)
	a.stride(clock)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event.keycode==KEY_LEFT: choose(selected-1)
	elif event.keycode==KEY_RIGHT: choose(selected+1)
	elif event.keycode in [KEY_M,KEY_X,KEY_P]: play(9+[KEY_M,KEY_X,KEY_P].find(event.keycode))
	elif event.keycode>=KEY_1 and event.keycode<=KEY_9: play(event.keycode-KEY_1)
	else: return
	get_viewport().set_input_as_handled()
