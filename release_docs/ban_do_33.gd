extends Node
# Standalone editor gallery. Reuses the same scene and board models as a real match.
const Atlas=preload("res://scripts/board/destinations.gd")
const Rules=preload("res://scripts/core/match_rules.gd")
const Gallery=preload("res://release_docs/ban_co_27.gd")
const UI=preload("res://scripts/ui/ui_theme.gd")
var demo:Gallery
var city:=0
var hour:=0
var n:=1
var sample:=0
var actions:Array[Button]=[]
var status:Label
var panel:Panel
var original_fx:=true

func _ready()->void:
	original_fx=bool(Engine.get_meta("ctp_night_fx",true))
	var layer:=CanvasLayer.new()
	layer.layer=100
	add_child(layer)
	panel=Panel.new()
	panel.theme=UI.night()
	panel.size=Vector2(350,276)
	panel.add_theme_stylebox_override("panel",UI.night_panel(Color("#101F2DEF"),17,Color("#456371"),0))
	layer.add_child(panel)
	status=Label.new()
	status.position=Vector2(14,5)
	status.size=Vector2(322,44)
	status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color",UI.GOLD)
	status.add_theme_font_size_override("font_size",18)
	panel.add_child(status)
	for i in 10:
		var b:=Button.new()
		panel.add_child(b)
		b.position=Vector2(12+(i%2)*166,51+floori(i/2.0)*44)
		b.size=Vector2(160,39)
		b.add_theme_font_size_override("font_size",16)
		b.pressed.connect(pick.bind(i))
		actions.append(b)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_load_city()

func _fit()->void:
	var rect:=get_viewport().get_visible_rect().size
	panel.scale=Vector2.ONE*minf(rect.x/1420.0,rect.y/868.0)
	panel.position=Vector2.ONE*rect.y*0.015

func _load_city()->void:
	if demo: demo.free()
	var r:=Rules.BASE.duplicate()
	r.city=city
	r.hour=hour
	get_tree().set_meta("offline_setup",{"rules":r,"count":4})
	demo=Gallery.new()
	add_child(demo)
	demo.set_process_unhandled_key_input(false)
	demo.bar.hide()
	demo.present(sample)
	get_tree().remove_meta("offline_setup")
	_sync()

func pick(index:int)->void:
	if index<5:
		city=index
		_load_city()
		return
	var scene:=demo.game.scenery as Node3D
	match index:
		5:
			hour=(hour+1)%3
			scene.hour=hour
		6:
			n=n%6+1
			hour=0
			scene.hour=0
		7:
			sample=(sample+1)%4
			demo.present(sample)
		8:
			Engine.set_meta("ctp_night_fx",not Engine.get_meta("ctp_night_fx",true))
			get_tree().call_group("ctp_ambient","apply_detail")
		9:
			get_tree().quit()
			return
	_sync()

func _sync()->void:
	demo.game.scenery.set_round(n,true)
	var label:="Đêm" if Atlas.night(city,hour,n) else "Ngày"
	status.text="%s  ·  %s  ·  Vòng %d"%[Atlas.TAGS[city],label,n]
	for i in 5:
		actions[i].text="%d   %s"%[i+1,Atlas.NAMES[i]]
		actions[i].add_theme_color_override("font_color",UI.GOLD if city==i else UI.NIGHT_TEXT)
	actions[5].text="D   "+Atlas.HOURS[hour]
	actions[6].text="R   Vòng tiếp"
	actions[7].text="B   "+["Bàn trống","Xây phố","Sự kiện","Chọn ô"][sample]
	actions[8].text="E   "+("Đang động" if Engine.get_meta("ctp_night_fx",true) else "Đang tĩnh")
	actions[9].text="F8   Thoát"

func _input(event:InputEvent)->void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var k:=[KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_D,KEY_R,KEY_B,KEY_E,KEY_F8].find(event.keycode)
	if k>=0:
		get_viewport().set_input_as_handled()
		pick(k)

func _exit_tree()->void:
	Engine.set_meta("ctp_night_fx",original_fx)
