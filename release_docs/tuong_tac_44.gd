extends "res://scripts/ui/foyer_layout.gd"
# Local-only gallery. It does not touch the room, an active match or saved settings.
const Bubble = preload("res://scripts/ui/reaction_bubble.gd")
const Palette = preload("res://scripts/ui/reaction_palette.gd")
var stage := preload("res://scripts/pho_hoi/lobby_stage.gd").new()
var palette := Palette.new()
var bubble: Bubble
var model_name: Label
var host: Panel
var mode_key: Button
var hero := 0
var mode := 0
var last := Vector2i(2,5)
var selected: Button

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#091722")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mount()
	caption(frame,"PHỐ HỘI    /    Tương tác",6,0,720,74,33,GOLD)
	caption(frame,"v4.5.0     •     XEM THỬ 3D",736,0,418,74,19,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	host = panel(frame,0,88,380,486,Color("#103339"),Color("#406969"),24)
	place(host,stage,0,80,380,334)
	model_name = caption(host,"",57,421,266,48,24,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	action(host,"‹",16,420,48,48,_change.bind(-1),26)
	action(host,"›",316,420,48,48,_change.bind(1),26)
	place(frame,palette,400,88,760,422)
	palette.close_button.hide()
	palette.title.text = "Chọn biểu cảm"
	palette.chosen.connect(play)
	mode_key = action(frame,"Đầy đủ",400,524,356,50,_mode,19)
	action(frame,"Phát lại",770,524,390,50,replay,20,"primary")
	caption(frame,"←   →    Đổi nhân vật       •       Space    Phát lại       •       M    Đổi hiệu ứng",8,596,1000,52,19,DIM)
	caption(frame,"F8    Thoát",1002,596,154,52,19,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	_change(0)

func _change(amount:int) -> void:
	hero = posmod(hero+amount,Cast.NAMES.size())
	stage.display(hero,NetworkManager.TOKEN_COLORS[hero%6])
	model_name.text = Cast.NAMES[hero]
	replay()

func _mode() -> void:
	mode = (mode+1)%3
	mode_key.text = ["Đầy đủ","Bong bóng tĩnh","Tắt hiển thị"][mode]
	replay()

func replay() -> void:
	play(last.x,last.y)

func play(kind:int,index:int) -> void:
	last = Vector2i(kind,index)
	if selected: selected.remove_theme_stylebox_override("normal")
	selected = palette.buttons[index+(8 if kind==1 else 0)]
	selected.add_theme_stylebox_override("normal",UI.night_panel(Color("#2a5256"),13,GOLD,4))
	if is_instance_valid(bubble):
		bubble.hide()
		bubble.queue_free()
		bubble = null
	stage.actor.reset_pose()
	if mode==2: return
	bubble = Bubble.new()
	host.add_child(bubble)
	var line:String = NetworkManager.SOCIAL_EMOTES[index] if kind==2 else NetworkManager.SOCIAL_PRESETS[index]
	bubble.setup(hero,Cast.NAMES[hero],stage.team,kind,line,mode==0)
	bubble.position = Vector2((380-bubble.size.x)*0.5,19)
	if mode==0: stage.actor.greet(Bubble.sticker(kind,line))

func _process(delta:float) -> void:
	if is_instance_valid(bubble) and bubble.elapsed<1.8: bubble.step(delta)

func _input(e:InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode==KEY_SPACE: replay()
	elif e.keycode==KEY_LEFT: _change(-1)
	elif e.keycode==KEY_RIGHT: _change(1)
	elif e.keycode==KEY_M: _mode()
	elif not palette.shortcut(e): return
	get_viewport().set_input_as_handled()
