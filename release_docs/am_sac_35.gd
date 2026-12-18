extends "res://scripts/ui/foyer_layout.gd"

const Atlas := preload("res://scripts/board/destinations.gd")
const City := preload("res://scripts/core/city_events.gd")
const Ribbon := preload("res://scripts/ui/city_ribbon.gd")
const Art := preload("res://scripts/ui/celebration.gd")
const Cards := preload("res://scripts/ui/card_panel.gd")
const V := preload("res://scripts/board/board_visuals.gd")
const EXTRA := ["Xúc xắc đôi","Cơ Hội","Khí Vận","Qua Xuất phát","Mua đất","Nâng cấp"]
const CUES := ["ph_double","ph_chance","ph_fortune","ph_start","ph_purchase","ph_upgrade"]
var ambience := preload("res://scripts/audio/soundscape.gd").new()
var dice := preload("res://scripts/ui/dice_stage.gd").new()
var fx := preload("res://scripts/pho_hoi/board_fx.gd").new()
var ribbon := Ribbon.new()
var medal := Cards.CardMedallion.new()
var viewport := SubViewport.new()
var image := TextureRect.new()
var lot := Node3D.new()
var preview := Control.new()
var maps: Array[Button] = []
var keys: Array[Button] = []
var title: Label
var note: Label
var toggle: Button
var active := 0
var city := 0
var previous := ""
var spin: Tween

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("081723")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mount()
	add_child(ambience)
	caption(frame,"PHỐ HỘI    /    Âm sắc Việt Nam",10,0,704,58,31,GOLD)
	caption(frame,"v3.5.0     •     ←   →    Đổi bản đồ     /     F8    Thoát",660,0,487,58,18,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		maps.append(action(frame,Atlas.NAMES[i],i*234,70,222,54,listen.bind(i),21))
	var box := panel(frame,0,142,700,414,Color("10313c"))
	title = caption(box,"",0,9,700,54,26,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	place(box,preview,0,64,700,266)
	place(preview,ribbon,110,96,480,88)
	ribbon.set_process(false)
	ribbon.left=2
	place(preview,dice,134,2,432,256)
	place(preview,medal,80,28,540,210)
	_build_lot()
	note = caption(box,"",12,345,676,42,19,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 12:
		var text: String = City.EVENTS[i][0] if i<6 else EXTRA[i-6]
		keys.append(action(frame,text,716+(i%2)*226,142+(i>>1)*70,218,60,play.bind(i),16))
	caption(frame,"1–6   Sự kiện      •      7–9   Xúc xắc và thẻ      •      Q / W / E   Xuất phát, mua đất, nâng cấp",8,565,1148,36,17,DIM)
	toggle = action(frame,"Tắt âm bản đồ",0,607,318,50,mute,18)
	action(frame,"‹    Trước",334,607,207,50,func(): play(posmod(active-1,12)),18)
	action(frame,"Sau    ›",554,607,207,50,func(): play((active+1)%12),18)
	action(frame,"Phát lại    ·    Space",774,607,386,50,func(): play(active),19,"primary")
	listen(0)
	play(0)

func _build_lot() -> void:
	place(preview,image,113,0,474,266)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	viewport.size = Vector2i(948,532)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	image.add_child(viewport)
	image.texture = viewport.get_texture()
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.18
	camera.position = Vector3(-3,3.8,6)
	camera.look_at(Vector3(0,.43,0))
	var light := DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-54,-30,0)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff5e0")
	env.ambient_light_energy = 0.78
	camera.environment = env
	viewport.add_child(fx)
	viewport.add_child(lot)
	V.cylinder(fx,1.08,1.09,.12,Vector3(0,-.095,0),Color("122331"),56)
	V.cylinder(fx,1.04,1.04,.038,Vector3(0,-.027,0),GOLD,56)
	V.cylinder(fx,1.0,1.0,.016,Vector3(0,-.008,0),Color("236264"),56)

func mark(items: Array[Button], n: int) -> void:
	for i in items.size():
		items[i].add_theme_stylebox_override("normal",UI.night_panel(Color("26505a") if i==n else PAPER,14,GOLD if i==n else EDGE,0))

func listen(n: int) -> void:
	city = posmod(n,5)
	mark(maps,city)
	ambience.select(city)
	note.text = Atlas.NAMES[city]+"     /     "+ambience.NOTES[city]

func mute() -> void:
	ambience.muted = not ambience.muted
	ambience.stream_paused = ambience.muted
	toggle.text = "Bật âm bản đồ" if ambience.muted else "Tắt âm bản đồ"

func play(i: int) -> void:
	if spin and spin.is_valid():
		spin.kill()
		AudioManager.stop_cue("dice_roll")
	if not previous.is_empty(): AudioManager.stop_cue(previous)
	active = i
	mark(keys,i)
	title.text = keys[i].text
	ribbon.visible = i<6
	dice.visible = i==6
	medal.visible = i==7 or i==8
	image.visible = i>=9
	for target in [ribbon,dice,medal]:
		for child in target.get_children():
			target.remove_child(child)
			child.queue_free()
	for child in lot.get_children(): child.queue_free()
	for child in fx.get_children():
		if child is Node3D and not child is MeshInstance3D: child.queue_free()
	previous = Art.SOUNDS[i] if i<6 else CUES[i-6]
	if i<6:
		ribbon.shown = i
		ribbon.accent = Color(City.EVENTS[i][2])
		ribbon.backing = UI.night_panel(Color("0e2230"),19,ribbon.accent,0)
		ribbon.update_badge(false,true)
		ribbon.queue_redraw()
		Art.new().burst(ribbon,i)
	elif i==6:
		dice.start(5,5)
		AudioManager.play_sfx("dice_roll")
		spin = create_tween()
		spin.tween_method(dice.advance,0.0,1.0,0.85)
		spin.tween_callback(dice.finish)
		spin.tween_callback(AudioManager.play_sfx.bind(previous))
		return
	elif i<9:
		if i==7: medal.set_card(Cards.CHANCE_INK,Cards.CHANCE_LIGHT,"move_to")
		else: medal.set_card(Cards.FORTUNE_INK,Cards.FORTUNE_LIGHT,"receive_money")
		Art.new().burst(medal,i)
	elif i==9:
		fx.start_bonus(Vector3.ZERO)
	else:
		var prop := Cast.model(Cast.BUILDINGS[0 if i==10 else 3],Color("e75e53"))
		lot.add_child(prop)
		prop.scale = Vector3(.48,.46,.46)
		prop.rotation.y = -.17
		if bool(Engine.get_meta("ctp_night_fx",true)):
			prop.scale.y = .02
			prop.create_tween().tween_property(prop,"scale:y",.46,.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			fx.construction(Vector3.ZERO,1 if i==10 else 3,false)
	AudioManager.play_sfx(previous)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var idx := [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_Q,KEY_W,KEY_E].find(event.keycode)
	if idx>=0: play(idx)
	elif event.keycode==KEY_LEFT: listen(city-1)
	elif event.keycode==KEY_RIGHT: listen(city+1)
	elif event.keycode==KEY_SPACE: play(active)
	else: return
	get_viewport().set_input_as_handled()
