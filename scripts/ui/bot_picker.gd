extends "res://scripts/ui/foyer_layout.gd"
const Styles=preload("res://scripts/core/bot_styles.gd")
signal done(picks:Array)
var draft:Array=[]
var selected:=0
var rows:Array[Button]=[]
var options:Array[Button]=[]
var captions:Array[Label]=[]
var dots:Array[Label]=[]
var current:Label
var cancel:Button
var apply:Button
var auto:Button
var reset:Button
var first:int

func open(lobby:Control,level:int) -> void:
	lobby.add_child(self)
	mount()
	draft=lobby.personas.duplicate()
	var count:=int(lobby.bots.value)
	first=int(lobby.count.value)-count
	selected=clampi(lobby.viewed-first,0,count-1)
	var top:=panel(frame,0,0,1160,76,Color("#0F202E"))
	caption(top,"PHỐ HỘI",24,0,146,76,23,GOLD)
	caption(top,"Phong cách AI",178,0,304,76,29)
	caption(top,"%d máy   •   Độ khó %s"%[count,Styles.LEVELS[level]],548,0,392,76,18,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	cancel=action(top,"Quay lại",966,14,172,48,_close.bind(false),18)
	var group:=panel(frame,0,92,320,484)
	caption(group,"Chọn máy",20,8,277,51,22,GOLD)
	for i in count:
		var seat:=first+i
		var row:=action(group,"",16,63+i*81,288,72,_focus_machine.bind(i),18)
		rows.append(row)
		place(row,Cast.portrait(lobby.host.selections[seat],54),10,9,54,54)
		var color:Color=NetworkManager.TOKEN_COLORS[seat]
		caption(row,"Máy %d   ·   Ghế %d"%[i+1,seat+1],78,5,202,28,16,color.lightened(0.52))
		captions.append(caption(row,"",78,31,202,33,19))
	var choices:=panel(frame,336,92,824,484,Color("#112331fa"))
	current=caption(choices,"",22,10,552,49,22,GOLD)
	auto=action(choices,"Ngẫu nhiên",610,12,192,45,_choose.bind(-1),18)
	for i in Styles.NAMES.size():
		var x:=20+398*(i%2)
		var y:=71+132*floori(i/2.0)
		var b:=action(choices,"",x,y,386,120,_choose.bind(i),18)
		options.append(b)
		caption(b,Styles.NAMES[i],18,9,281,33,21,MINT if i%2 else GOLD)
		dots.append(caption(b,"",290,10,80,30,15,MINT,HORIZONTAL_ALIGNMENT_RIGHT))
		var desc:=caption(b,Styles.NOTES[i],18,42,350,66,17,DIM)
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	var bottom:=panel(frame,0,590,1160,70,Color("#0E1C29"))
	caption(bottom,"Máy chọn ngẫu nhiên sẽ nhận các phong cách khác nhau.",20,0,621,70,17,DIM)
	reset=action(bottom,"Ngẫu nhiên tất cả",656,11,236,48,_reset,18)
	apply=action(bottom,"Áp dụng",906,11,234,48,_close.bind(true),19,"primary")
	_focus_machine(selected)
	rows[selected].grab_focus()

func _focus_machine(i:int) -> void:
	selected=i
	current.text="Máy %d   /   %s"%[i+1,Styles.title(draft[i])]
	for j in rows.size():
		captions[j].text=Styles.title(draft[j])
		_mark(rows[j],i==j)
	for j in options.size():
		_mark(options[j],draft[i]==j)
		dots[j].text="Đã chọn" if draft[i]==j else ""
	_mark(auto,draft[i]<0)

func _mark(button:Button,on:bool) -> void:
	for state in ["normal","focus","hover"]:
		var box:=UI.night_panel(Color("#1b4147") if on else (Color("#1a3040") if state=="normal" else Color("#294659")),14,MINT if on else (GOLD if state!="normal" else EDGE),2)
		box.set_border_width_all(2 if on else 1)
		if state=="focus": box.draw_center=false
		button.add_theme_stylebox_override(state,box)

func _choose(id:int) -> void:
	draft[selected]=id
	_focus_machine(selected)

func _reset() -> void:
	draft.fill(-1)
	_focus_machine(selected)

func _close(commit:bool) -> void:
	if is_queued_for_deletion(): return
	hide()
	queue_free()
	done.emit(draft if commit else [])

func _input(event:InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close(false)
