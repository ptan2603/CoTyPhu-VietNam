extends "res://scripts/ui/foyer_layout.gd"
const Icon = preload("res://scripts/ui/reaction_icon.gd")
const EXTENT := Vector2(760,422)
signal chosen(kind:int,index:int)
signal closed
var buttons: Array[Button]=[]
var footer: Label
var title: Label
var close_button: Button
var locked := false
var hint := "1 – 8   Biểu cảm      •      Shift + 1 – 8   Câu nhanh"

func _ready() -> void:
	size = EXTENT
	add_child(frame)
	frame.size = EXTENT
	theme = UI.night()
	mouse_filter = MOUSE_FILTER_STOP
	panel(frame,0,0,760,422,Color("#102435"),Color("#688489"),24)
	title = caption(frame,"Biểu cảm",24,13,614,42,25,GOLD)
	close_button = action(frame,"Đóng",638,12,100,42,closed.emit,17)
	for i in 8:
		var x := 24+i*90
		var item := action(frame,"",x,69,82,104,_send.bind(2,i))
		buttons.append(item)
		item.tooltip_text = "%d  ·  %s"%[i+1,NetworkManager.SOCIAL_EMOTES[i]]
		place(item,Icon.new(i),10,5,62,62)
		caption(item,NetworkManager.SOCIAL_EMOTES[i],1,68,80,27,15,UI.NIGHT_TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	caption(frame,"Câu nhanh",24,183,420,39,21,MINT)
	for i in 8:
		var item := action(frame,NetworkManager.SOCIAL_PRESETS[i],24+(i%4)*180,232+int(i/4)*66,172,56,_send.bind(1,i),17)
		item.tooltip_text = "Shift + %d"%[i+1]
		buttons.append(item)
	footer = caption(frame,hint,25,366,710,40,17,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	for b in buttons: b.focus_mode = FOCUS_NONE
	close_button.focus_mode = FOCUS_NONE

func lock_for(ms:int) -> void:
	if locked != (ms>0):
		locked = ms>0
		for b in buttons:
			b.disabled = locked
			b.modulate.a = 0.61 if locked else 1.0
	footer.text = "Gửi tiếp sau %.1f giây"%(ceilf(ms/100.0)/10.0) if locked else hint

func _send(kind:int,index:int) -> void:
	if not locked: chosen.emit(kind,index)

func shortcut(e:InputEventKey) -> bool:
	if e.keycode<KEY_1 or e.keycode>KEY_8 or e.ctrl_pressed or e.alt_pressed or e.meta_pressed: return false
	_send(1 if e.shift_pressed else 2,e.keycode-KEY_1)
	return true
